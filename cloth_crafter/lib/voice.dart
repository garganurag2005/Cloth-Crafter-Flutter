part of 'main.dart';

Uint8List voiceWav(Uint8List pcm) {
  final n = pcm.length.clamp(0, 640000).toInt() & ~1;
  final bytes = Uint8List(44 + n);
  final h = ByteData.sublistView(bytes);
  void tag(int i, String s) => bytes.setAll(i, s.codeUnits);
  void u32(int i, int v) => h.setUint32(i, v, Endian.little);
  void u16(int i, int v) => h.setUint16(i, v, Endian.little);
  tag(0, 'RIFF');
  u32(4, n + 36);
  tag(8, 'WAVEfmt ');
  u32(16, 16);
  u16(20, 1);
  u16(22, 1);
  u32(24, 16000);
  u32(28, 32000);
  u16(32, 2);
  u16(34, 16);
  tag(36, 'data');
  u32(40, n);
  bytes.setRange(44, 44 + n, pcm);
  return bytes;
}

class VoiceClip extends StatefulWidget {
  final Blob clip;
  const VoiceClip(this.clip, {super.key});
  @override
  State<VoiceClip> createState() => _VoiceClipState();
}

class _VoiceClipState extends State<VoiceClip> {
  final player = AudioPlayer();
  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<PlayerState>(
    stream: player.onPlayerStateChanged,
    builder: (context, s) {
      final playing = s.data == PlayerState.playing;
      return TextButton.icon(
        icon: Icon(playing ? Icons.stop : Icons.play_arrow),
        label: Text(
          '${playing ? "Stop" : "Play"} · ${((widget.clip.bytes.length - 44) / 32000).ceil()}s',
        ),
        onPressed: () async {
          try {
            if (playing) {
              await player.stop();
            } else {
              await player.play(
                BytesSource(widget.clip.bytes, mimeType: 'audio/wav'),
              );
            }
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cannot play this recording.')),
              );
            }
          }
        },
      );
    },
  );
}

bool currentCall(Data? d, DateTime now) {
  final started = d?['started'];
  return started is Timestamp &&
      now.difference(started.toDate()).inSeconds <
          (d!.containsKey('answer') ? 3600 : 45);
}

class VoicePanel extends StatefulWidget {
  final Ref ref;
  const VoicePanel(this.ref, {super.key});
  @override
  State<VoicePanel> createState() => _VoicePanelState();
}

class _VoicePanelState extends State<VoicePanel> with WidgetsBindingObserver {
  late final call = widget.ref.collection('calls').doc('current');
  late final user = me;
  StreamSubscription? events, audio;
  AudioRecorder? recorder;
  final samples = BytesBuilder(copy: true);
  Timer? clock, limit;
  Blob? draft;
  Ref? draftRef;
  int seconds = 0, epoch = 0;
  String? status, session, error;
  bool muted = false, busy = false, recording = false, answered = false;
  Data? remote;
  rtc.MediaStream? mic;
  rtc.RTCPeerConnection? peer;
  rtc.RTCVideoRenderer? sink;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    events = call
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snap) {
            if (!mounted ||
                snap.metadata.hasPendingWrites ||
                snap.metadata.isFromCache) {
              return;
            }
            remote = snap.data();
            if (session != null && status != 'Preparing call…') {
              if (remote?['session'] != session) {
                end('Call ended', remove: false);
                return;
              }
              if (remote?['caller'] == user &&
                  remote?['answer'] != null &&
                  !answered) {
                answered = true;
                applyAnswer(remote!);
              }
            }
            setState(() {});
          },
          onError: (_) {
            if (mounted) {
              setState(
                () => error = 'Voice calls unavailable. Check your connection.',
              );
            }
          },
        );
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (recording) {
        setState(() => seconds++);
        if (seconds >= 20) finishNote();
      }
      if (remote != null && !currentCall(remote, DateTime.now())) {
        if (session == remote?['session']) end('Call expired');
        setState(() => remote = null);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (recording) finishNote();
      if (session != null) end('Call ended');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    events?.cancel();
    audio?.cancel();
    recorder?.dispose();
    release();
    super.dispose();
  }

  Future<void> startNote() async {
    final r = recorder ??= AudioRecorder();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await r.hasPermission()) throw StateError('permission');
      if (!mounted) return;
      samples.clear();
      final stream = await r.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      if (!mounted) {
        await r.dispose();
        return;
      }
      seconds = 0;
      recording = true;
      audio = stream.listen((chunk) {
        if (samples.length < 640000) samples.add(chunk);
        if (samples.length >= 640000) finishNote();
      }, onError: (_) => finishNote(discard: true));
    } catch (_) {
      error = 'Cannot record. Allow microphone access and try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finishNote({bool discard = false}) async {
    if (!recording) return;
    setState(() {
      recording = false;
      busy = true;
    });
    try {
      await recorder?.stop();
      await audio?.cancel();
      if (!mounted || discard) return;
      if (samples.length < 3200) {
        error = 'Hold a little longer. Try recording again.';
        return;
      }
      draft = Blob(voiceWav(samples.takeBytes()));
      draftRef = widget.ref.collection('messages').doc();
    } catch (_) {
      error = 'Recording stopped. Try again.';
    } finally {
      samples.clear();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sendNote() async {
    final message = draftRef!;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final batch = db.batch();
      if (demo || const bool.fromEnvironment('CHAT_LIMIT')) {
        batch.set(widget.ref.collection('senders').doc(user), {
          'time': FieldValue.serverTimestamp(),
          'message': message.id,
        });
      }
      batch.set(message, {
        'author': user,
        'text': 'Voice message',
        'voice': draft,
        'time': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      draft = null;
      draftRef = null;
    } catch (_) {
      error = 'Could not send. Check your connection and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> removeSession(String id) async {
    try {
      await db.runTransaction((tx) async {
        if ((await tx.get(call)).data()?['session'] == id) tx.delete(call);
      });
    } catch (_) {}
  }

  void release({bool remove = true}) {
    epoch++;
    limit?.cancel();
    final old = session;
    session = null;
    if (remove && old != null) unawaited(removeSession(old));
    final tracks = mic?.getTracks() ?? [];
    for (final t in tracks) {
      t.stop();
    }
    mic?.dispose();
    mic = null;
    peer?.close();
    peer?.dispose();
    peer = null;
    sink?.dispose();
    sink = null;
    status = null;
    muted = false;
    answered = false;
  }

  void end(String why, {bool remove = true}) {
    release(remove: remove);
    if (mounted) setState(() => error = why);
  }

  Future<void> applyAnswer(Data d) async {
    final id = session;
    try {
      await peer!.setRemoteDescription(
        rtc.RTCSessionDescription(d['answer'], 'answer'),
      );
    } catch (_) {
      if (session == id) end('Could not connect. Try again.');
    }
  }

  Future<void> connect([Data? invite]) async {
    final gen = ++epoch;
    final id = invite?['session'] ?? call.collection('ids').doc().id;
    setState(() {
      session = id;
      status = 'Preparing call…';
      error = null;
    });
    bool alive() => mounted && gen == epoch;
    try {
      final stream = await rtc.navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': false,
      });
      if (!alive()) {
        for (final t in stream.getTracks()) {
          await t.stop();
        }
        await stream.dispose();
        return;
      }
      mic = stream;
      final pc = await rtc.createPeerConnection({
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
        ],
      });
      if (!alive()) {
        await pc.dispose();
        return;
      }
      peer = pc;
      if (kIsWeb) {
        final renderer = rtc.RTCVideoRenderer();
        await renderer.initialize();
        if (!alive()) {
          await renderer.dispose();
          return;
        }
        sink = renderer;
        pc.onTrack = (e) {
          if (alive() && e.streams.isNotEmpty) {
            renderer.srcObject = e.streams.first;
          }
        };
      }
      pc.onConnectionState = (v) {
        if (!alive()) return;
        if (v == rtc.RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          limit?.cancel();
          setState(() => status = 'Connected');
        } else if (v ==
            rtc.RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          end('Call failed. Try another network.');
        }
      };
      for (final t in stream.getAudioTracks()) {
        await pc.addTrack(t, stream);
      }
      if (invite != null) {
        await pc.setRemoteDescription(
          rtc.RTCSessionDescription(invite['offer'], 'offer'),
        );
      }
      final ready = Completer<void>();
      pc.onIceGatheringState = (state) {
        if (state == rtc.RTCIceGatheringState.RTCIceGatheringStateComplete &&
            !ready.isCompleted) {
          ready.complete();
        }
      };
      await pc.setLocalDescription(
        invite == null ? await pc.createOffer() : await pc.createAnswer(),
      );
      await ready.future.timeout(const Duration(seconds: 6), onTimeout: () {});
      final sdp = (await pc.getLocalDescription())!.sdp!;
      if (!alive()) return;
      await db.runTransaction((tx) async {
        final data = (await tx.get(call)).data();
        if (!alive()) throw StateError('cancelled');
        if (invite == null) {
          if (currentCall(data, DateTime.now())) throw StateError('busy');
          tx.set(call, {
            'session': id,
            'caller': user,
            'started': FieldValue.serverTimestamp(),
            'offer': sdp,
          });
        } else {
          if (data?['session'] != id || data?['answer'] != null) {
            throw StateError('expired');
          }
          tx.update(call, {'answer': sdp});
        }
      });
      if (!alive()) {
        await removeSession(id);
        return;
      }
      if (status != 'Connected') {
        setState(() => status = invite == null ? 'Calling…' : 'Connecting…');
        limit = Timer(const Duration(seconds: 45), () {
          if (alive()) end('No connection. Try again.');
        });
      }
      final latest = (await call.get(
        const GetOptions(source: Source.server),
      )).data();
      if (!alive()) return;
      if (latest?['session'] != id) {
        end('Call ended', remove: false);
        return;
      }
      if (invite == null && latest?['answer'] != null && !answered) {
        answered = true;
        await applyAnswer(latest!);
      }
    } catch (_) {
      if (alive()) {
        end('Could not start call. Check microphone access and connection.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = currentCall(remote, DateTime.now());
    final incoming =
        active && remote?['caller'] != user && remote?['answer'] == null;
    return Column(
      children: [
        if (error != null) Text(error!),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (recording) ...[
              Text('Recording · ${seconds}s / 20s'),
              IconButton(
                tooltip: 'Discard',
                onPressed: () => finishNote(discard: true),
                icon: const Icon(Icons.delete_outline),
              ),
              FilledButton(
                onPressed: () => finishNote(),
                child: const Text('Stop'),
              ),
            ] else if (draft != null) ...[
              VoiceClip(draft!),
              IconButton(
                tooltip: 'Discard',
                onPressed: busy
                    ? null
                    : () => setState(() {
                        draft = null;
                        draftRef = null;
                      }),
                icon: const Icon(Icons.delete_outline),
              ),
              FilledButton(
                onPressed: busy ? null : sendNote,
                child: Text(busy ? 'Sending…' : 'Send voice'),
              ),
            ] else if (session != null) ...[
              Text(status!),
              if (mic != null)
                IconButton(
                  tooltip: muted ? 'Unmute' : 'Mute',
                  onPressed: () => setState(() {
                    muted = !muted;
                    for (final t in mic!.getAudioTracks()) {
                      t.enabled = !muted;
                    }
                  }),
                  icon: Icon(muted ? Icons.mic_off : Icons.mic),
                ),
              TextButton.icon(
                onPressed: () => end('Call ended'),
                icon: const Icon(Icons.call_end, color: Colors.red),
                label: const Text('Hang up'),
              ),
            ] else if (busy)
              const CircularProgressIndicator()
            else if (incoming) ...[
              const Text('Incoming voice call'),
              FilledButton(
                onPressed: () => connect(remote),
                child: const Text('Answer'),
              ),
              TextButton(
                onPressed: () => removeSession(remote!['session']),
                child: const Text('Decline'),
              ),
            ] else if (active) ...[
              const Text('Call in progress'),
              TextButton(
                onPressed: () => removeSession(remote!['session']),
                child: const Text('End call'),
              ),
            ] else ...[
              TextButton.icon(
                onPressed: startNote,
                icon: const Icon(Icons.mic),
                label: const Text('Voice message'),
              ),
              TextButton.icon(
                onPressed: () => connect(),
                icon: const Icon(Icons.call),
                label: const Text('Voice call'),
              ),
            ],
          ],
        ),
        if (!recording && draft == null && session == null && !active)
          Text(
            'For calls, both people need this chat open.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}
