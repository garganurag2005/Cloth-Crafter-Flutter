part of 'main.dart';

Data status(String s) => {
  'status': s,
  'history': {s: FieldValue.serverTimestamp()},
};
Widget request(String peer, String provider, String name, [Dress? design]) {
  final ref = db.collection('orders').doc();
  return Editor(
    'New request',
    {
      'title': 'Garment type',
      'measurements': design == null
          ? 'Measurements with units'
          : 'Measurements (cm or inches)',
      'notes': 'Special instructions (optional)',
    },
    (data) => ref.set({
      ...data,
      'owner': me,
      'peer': peer,
      'provider': provider,
      'name': name,
      ...status('Requested'),
    }),
    initial: {
      'service': design == null ? 'Stitching' : 'Custom outfit',
      if (design != null) 'title': design.name,
      'notes': design?.brief ?? '',
    },
    dateKey: 'preferred',
    photoPath: 'references/$me/${ref.id}',
    submit: 'Send request',
  );
}

Future<void> advance(
  Ref ref,
  String from,
  String to, [
  Data extra = const {},
]) => db.runTransaction<void>((tx) async {
  final current = await tx.get(ref);
  if (current['status'] != from) {
    throw 'Status has changed. Check the timeline.';
  }
  tx.update(ref, {
    'status': to,
    'history.$to': FieldValue.serverTimestamp(),
    ...extra,
  });
});

Widget jobs(BuildContext context, bool tailor) => tailor
    ? watch(
        db.collection('applications').where('owner', isEqualTo: me).snapshots(),
        (s) => jobCards(context, true, s.docs.map((a) => a.id).toSet()),
      )
    : jobCards(context, false, {});
Widget jobCards(BuildContext context, bool tailor, Set<String> applied) {
  final all = db.collection('jobs');
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!tailor)
        FilledButton.icon(
          icon: const Icon(Icons.add),
          onPressed: () {
            final job = all.doc();
            open(
              context,
              Editor(
                'New job',
                {
                  'title': 'Job title',
                  'skills': 'Required skills',
                  'city': 'Location',
                  'pay': 'Pay range and period',
                  'type': 'Work type',
                },
                (d) => job.set({...d, 'peer': me}),
                submit: 'Publish job',
              ),
            );
          },
          label: const Text('Post a job'),
        ),
      listing(
        tailor ? all : all.where('peer', isEqualTo: me),
        (ref, d) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(d['title']),
                Text("${d['city']} • ${d['type']}"),
                note("${d['skills']}\n${d['pay']}"),
                if (tailor) ...[
                  TextButton(
                    onPressed: () => open(context, ProviderView(d['peer'])),
                    child: const Text('View boutique'),
                  ),
                  Builder(
                    builder: (context) {
                      final id = '${ref.id}_$me';
                      if (applied.contains(id)) {
                        return TextButton(
                          onPressed: () =>
                              open(context, Thread(doc('applications/$id'))),
                          child: const Text('View application'),
                        );
                      }
                      return ActionButton(
                        'Apply with my profile',
                        () => doc('applications/$id').set({
                          'job': ref.id,
                          'title': d['title'],
                          'owner': me,
                          'peer': d['peer'],
                          ...status('Applied'),
                        }),
                      );
                    },
                  ),
                ] else
                  TextButton(
                    onPressed: () => open(
                      context,
                      page(d['title'], [
                        threads(context, 'applications', false, job: ref.id),
                      ]),
                    ),
                    child: const Text('Review applicants'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

Widget threads(BuildContext c, String kind, bool owner, {String? job}) {
  final apps = kind == 'applications';
  var query = db
      .collection(kind)
      .where(owner ? 'owner' : 'peer', isEqualTo: me);
  if (job != null) query = query.where('job', isEqualTo: job);
  Widget tile(Ref ref, Data d, Map<String, String> names) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(12),
      leading: CircleAvatar(
        child: Icon(apps ? Icons.work_outline : Icons.checkroom),
      ),
      title: Text(d['title']),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (apps)
            Text(
              names[d[owner ? 'peer' : 'owner']] ?? 'Profile unavailable',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          else
            Text(d[owner ? 'provider' : 'name']),
          Chip(label: Text(d['status'])),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => open(c, Thread(ref)),
    ),
  );
  return Paged(
    query,
    render: (s) {
      if (s.docs.isEmpty) {
        return note(
          apps
              ? 'No applications yet.'
              : 'New requests and quotes will appear here.',
        );
      }
      Widget group(List<QueryDocumentSnapshot<Data>> rows) {
        Widget cards(Map<String, String> names) => Column(
          children: [
            for (final row in rows) tile(row.reference, row.data(), names),
          ],
        );
        if (!apps) return cards({});
        final ids = rows
            .map((r) => r[owner ? 'peer' : 'owner'] as String)
            .toSet()
            .toList();
        return watch(
          db
              .collection('providers')
              .where(FieldPath.documentId, whereIn: ids)
              .snapshots(),
          (profiles) =>
              cards({for (final p in profiles.docs) p.id: p['name'] as String}),
        );
      }

      return Column(
        children: [
          for (int i = 0; i < s.size; i += 16)
            group(s.docs.skip(i).take(16).toList()),
        ],
      );
    },
  );
}

List<String> options(String state, bool owner) => switch ((state, owner)) {
  ('Applied', false) => ['Shortlisted', 'Hired', 'Rejected'],
  ('Shortlisted', false) => ['Hired', 'Rejected'],
  ('Requested', false) => ['Quoted', 'Declined'],
  ('Quoted', true) => ['Confirmed', 'Quote declined'],
  ('Confirmed', false) => ['In progress'],
  ('In progress', false) => ['Ready'],
  ('Ready', false) => ['Delivered'],
  _ => [],
};

class Thread extends StatelessWidget {
  final Ref ref;
  const Thread(this.ref, {super.key});
  @override
  Widget build(BuildContext context) {
    final apps = ref.parent.id == 'applications';
    return page(apps ? 'Application' : 'Order details', [
      record(ref, (d) {
        final owner = d['owner'] == me;
        final String state = d['status'];
        final history = (d['history'] as Map).entries.toList()
          ..sort(
            (a, b) =>
                ((a.value as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 52)
                    .compareTo(
                      (b.value as Timestamp?)?.millisecondsSinceEpoch ??
                          1 << 52,
                    ),
          );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading(d['title']),
            Text(
              state,
              style: const TextStyle(color: plum, fontWeight: FontWeight.bold),
            ),
            if (apps) ...[
              record(
                doc("jobs/${d['job']}"),
                (j) => note(
                  "${j['city']} • ${j['type']}\n${j['skills']}\n${j['pay']}",
                ),
              ),
              OutlinedButton(
                onPressed: () =>
                    open(context, ProviderView(d[owner ? 'peer' : 'owner'])),
                child: Text(owner ? 'View boutique' : 'View tailor profile'),
              ),
            ] else ...[
              note(
                "${d['name']} • ${d['provider']}\n${d['service']} • Preferred ${day(d['preferred'])}",
              ),
              if (owner) record(doc("providers/${d['peer']}"), directions),
              Text("Measurements\n${d['measurements']}"),
              for (final dress in dresses)
                if (d['notes'].toString().startsWith('[CC-${dress.code}]'))
                  SizedBox(height: 250, child: dress.photo()),
              note(d['notes']),
              if (d['photos'].isNotEmpty)
                gallery("references/${d['owner']}/${ref.id}", d['photos']),
              if (d.containsKey('amount'))
                Card(
                  child: ListTile(
                    title: Text("₹${d['amount']}"),
                    subtitle: Text("Estimated delivery ${day(d['delivery'])}"),
                  ),
                ),
            ],
            for (final to in options(state, owner))
              if (to == 'Quoted')
                FilledButton(
                  onPressed: () => open(
                    context,
                    Editor(
                      'Your quote',
                      {'amount': 'Amount in whole rupees'},
                      (v) => advance(ref, state, to, v),
                      dateKey: 'delivery',
                      submit: 'Send quote',
                    ),
                  ),
                  child: const Text('Prepare quote'),
                )
              else
                ActionButton(
                  const {
                        'Confirmed': 'Accept quote',
                        'Declined': 'Decline request',
                        'Quote declined': 'Decline quote',
                        'Hired': 'Hire',
                        'Rejected': 'Reject',
                        'Shortlisted': 'Shortlist',
                        'In progress': 'Start work',
                      }[to] ??
                      'Mark $to',
                  () => advance(ref, state, to),
                ),
            if (owner && state == 'Delivered')
              watch(
                doc('reviews/${ref.id}').snapshots(),
                (r) => r.exists
                    ? note('Review submitted')
                    : FilledButton(
                        onPressed: () => open(
                          context,
                          Editor(
                            'Public review',
                            {'stars': 'Stars (1–5)', 'text': 'Your review'},
                            (v) async {
                              final stars = int.tryParse(v['stars']) ?? 0;
                              if (stars < 1 || stars > 5) {
                                throw 'Choose 1 to 5 stars';
                              }
                              await r.reference.set({
                                ...v,
                                'stars': stars,
                                'peer': d['peer'],
                              });
                            },
                          ),
                        ),
                        child: const Text('Leave a review'),
                      ),
              ),
            heading('Timeline'),
            for (final e in history)
              ListTile(
                dense: true,
                leading: const Icon(Icons.check_circle, color: plum),
                title: Text(e.key),
                subtitle: Text(
                  e.value == null
                      ? 'Saving…'
                      : e.value.toDate().toLocal().toString().substring(0, 16),
                ),
              ),
            heading('Conversation'),
            VoicePanel(ref, key: ValueKey(ref.path)),
            Chat(ref),
          ],
        );
      }),
    ]);
  }
}

class Chat extends StatefulWidget {
  final Ref ref;
  const Chat(this.ref, {super.key});
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final controller = TextEditingController();
  Ref? retryMessage;
  String? retryText;
  final cooldown = Stopwatch();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.ref.collection('messages');
    return Column(
      children: [
        listing(
          messages.orderBy('time'),
          (_, m) => Align(
            alignment: m['author'] == me
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Card(
              color: m['author'] == me ? const Color(0xffefdce8) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (m['voice'] is Blob)
                      VoiceClip(m['voice'], key: ValueKey(m['voice']))
                    else
                      Text(m['text']),
                    if (m['author'] == me)
                      Text(
                        m['_pending'] == true ? 'Sending…' : 'Sent',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                  ],
                ),
              ),
            ),
          ),
          recent: true,
          empty: 'Start a conversation.',
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: const InputDecoration(hintText: 'Message'),
                maxLength: 2000,
              ),
            ),
            ActionButton('Send', () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              if (cooldown.isRunning && cooldown.elapsedMilliseconds < 1000) {
                throw 'Wait one second before sending again.';
              }
              cooldown
                ..reset()
                ..start();
              final message = retryText == text && retryMessage != null
                  ? retryMessage!
                  : messages.doc();
              retryText = text;
              retryMessage = message;
              final batch = db.batch();
              if (demo || const bool.fromEnvironment('CHAT_LIMIT')) {
                batch.set(widget.ref.collection('senders').doc(me), {
                  'time': FieldValue.serverTimestamp(),
                  'message': message.id,
                });
              }
              batch.set(message, {
                'author': me,
                'text': text,
                'time': FieldValue.serverTimestamp(),
              });
              try {
                await batch.commit().timeout(const Duration(seconds: 25));
                retryMessage = null;
                retryText = null;
              } on FirebaseException catch (e) {
                if (e.code != 'permission-denied') rethrow;
                final existing = await message
                    .get(const GetOptions(source: Source.server))
                    .timeout(const Duration(seconds: 10));
                if (existing.exists &&
                    existing.data()?['author'] == me &&
                    existing.data()?['text'] == text) {
                  retryMessage = null;
                  retryText = null;
                  if (mounted && controller.text.trim() == text) {
                    controller.clear();
                  }
                  return;
                }
                throw 'Message blocked. Wait a second and try again.';
              }
              if (mounted && controller.text.trim() == text) controller.clear();
            }),
          ],
        ),
      ],
    );
  }
}
