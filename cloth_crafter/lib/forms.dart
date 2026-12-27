part of 'main.dart';

String day(dynamic value) => value is Timestamp
    ? value.toDate().toLocal().toString().substring(0, 10)
    : 'Choose date';

class Editor extends StatefulWidget {
  final String title, submit;
  final Map<String, String> fields;
  final Data initial;
  final String? photoPath, dateKey;
  final bool onboarding;
  final Future<void> Function(Data) save;
  const Editor(
    this.title,
    this.fields,
    this.save, {
    this.submit = 'Save',
    this.initial = const {},
    this.photoPath,
    this.dateKey,
    this.onboarding = false,
    super.key,
  });
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final Data values = {...widget.initial};
  late final photos = List<String>.from(values['photos'] ?? []);
  final pending = <XFile>[];
  @override
  Widget build(BuildContext context) {
    final date = widget.dateKey;
    return page(widget.title, [
      heading(widget.title),
      for (final d in dresses)
        if (widget.initial["notes"].toString().startsWith("[CC-${d.code}]"))
          note(
            "Include ${d.measure.toLowerCase()}. Keep [CC-${d.code}] in the instructions to share the sample.",
          ),
      for (final entry in widget.fields.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextFormField(
            initialValue: values[entry.key]?.toString(),
            maxLines: entry.key == 'amount' ? 1 : 3,
            minLines: 1,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: entry.value,
              counterText: '',
            ),
            keyboardType: entry.key == 'amount'
                ? TextInputType.number
                : TextInputType.multiline,
            onChanged: (v) => values[entry.key] = v.trim(),
          ),
        ),
      if (values.containsKey('service'))
        DropdownButtonFormField<String>(
          initialValue: values['service'],
          items: [
            for (final s in ['Stitching', 'Alterations', 'Custom outfit'])
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: (s) => values['service'] = s,
        ),
      if (values.containsKey('available'))
        SwitchListTile(
          title: const Text('Accepting requests'),
          value: values['available'],
          onChanged: (b) => setState(() => values['available'] = b),
        ),
      if (date != null)
        ListTile(
          leading: const Icon(Icons.calendar_month),
          title: Text(
            date == 'delivery' ? 'Estimated delivery' : 'Preferred date',
          ),
          subtitle: Text(day(values[date])),
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              firstDate: now,
              lastDate: DateTime(now.year + 3),
            );
            if (picked != null) {
              setState(
                () => values[date] = Timestamp.fromDate(
                  DateTime(picked.year, picked.month, picked.day, 23, 59),
                ),
              );
            }
          },
        ),
      if (widget.photoPath != null) ...[
        if (photos.isNotEmpty) gallery(widget.photoPath!, photos),
        Wrap(
          children: [
            for (final file in [...photos, ...pending])
              InputChip(
                label: Text(
                  'Photo ${[...photos, ...pending].indexOf(file) + 1}',
                ),
                onDeleted: () => setState(() {
                  photos.remove(file);
                  pending.remove(file);
                }),
              ),
          ],
        ),
        if (photos.length + pending.length < 8)
          ActionButton('Add photo', () async {
            final file = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: usePhotoDocuments ? 1280 : 1600,
              maxHeight: usePhotoDocuments ? 1280 : null,
              imageQuality: usePhotoDocuments ? 74 : 85,
            );
            if (file != null && mounted) setState(() => pending.add(file));
          }),
      ],
      ActionButton(widget.submit, () async {
        for (final e in widget.fields.entries) {
          if (e.key != 'notes' &&
              (values[e.key] ?? '').toString().trim().isEmpty) {
            throw 'Enter ${e.value}';
          }
        }
        if (date != null && values[date] == null) throw 'Select a date';
        final data = {...values};
        if (data.containsKey('amount')) {
          final amount = int.tryParse(data['amount'].toString()) ?? 0;
          if (amount <= 0) throw 'Enter a positive whole amount';
          data['amount'] = amount;
        }
        if (widget.photoPath != null) {
          while (pending.isNotEmpty) {
            final file = pending.first;
            final original = await file.readAsBytes();
            if (original.isEmpty) throw 'Invalid image';
            final bytes = await optimize(original);
            if (bytes.length >= 8388608) throw 'Use an image smaller than 8 MB';
            final id = db.collection('ids').doc().id;
            final type = bytes.first == 137
                ? 'png'
                : bytes.first == 82
                ? 'webp'
                : 'jpeg';
            if (usePhotoDocuments) {
              if (bytes.length > 900000) {
                throw 'Please choose a smaller photo (under 900 KB after compression).';
              }
              await photoDocument(
                '${widget.photoPath}/$id',
              ).set({'image': Blob(bytes)});
            } else {
              await storage
                  .ref('${widget.photoPath}/$id')
                  .putData(bytes, SettableMetadata(contentType: 'image/$type'));
            }
            photos.add(id);
            pending.removeAt(0);
          }
          data['photos'] = photos;
        }
        await widget.save(data);
        if (context.mounted && !widget.onboarding) context.pop();
      }),
    ], actions: widget.onboarding ? [logout()] : null);
  }
}

Widget gallery(String path, List photos) {
  if (!path.startsWith('portfolio/')) {
    return SizedBox(
      height: 200,
      child: PageView(
        children: [
          for (final file in photos)
            Photo('$path/$file', key: ValueKey('$path/$file')),
        ],
      ),
    );
  }
  return Column(
    children: [
      AspectRatio(
        aspectRatio: 1.5,
        child: PageView.builder(
          itemCount: photos.length,
          itemBuilder: (_, i) =>
              Photo('$path/${photos[i]}', key: ValueKey('$path/${photos[i]}')),
        ),
      ),
      if (photos.length > 1)
        Text('Swipe to browse all ${photos.length} photos'),
    ],
  );
}

Future<Uint8List> optimize(Uint8List original) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return original;
  }
  try {
    final result = await const MethodChannel(
      'cloth/photos',
    ).invokeMethod<Uint8List>('webp', original);
    if (result != null &&
        result.isNotEmpty &&
        result.length < original.length) {
      return result;
    }
  } on PlatformException {
    return original;
  }
  return original;
}

final portfolioCache = <String, Future<Uint8List?>>{};
Future<Uint8List?> cachedPhoto(String path) async {
  if (!path.startsWith('portfolio/') || !usePhotoDocuments) {
    return readPhoto(path);
  }
  final pending = portfolioCache.remove(path) ?? readPhoto(path);
  portfolioCache[path] = pending;
  if (portfolioCache.length > 12) {
    portfolioCache.remove(portfolioCache.keys.first);
  }
  try {
    return await pending;
  } catch (_) {
    if (identical(portfolioCache[path], pending)) portfolioCache.remove(path);
    rethrow;
  }
}

class Photo extends StatefulWidget {
  final String path;
  const Photo(this.path, {super.key});
  @override
  State<Photo> createState() => _PhotoState();
}

Ref photoDocument(String path) {
  final parts = path.split('/');
  if (parts.first == 'portfolio' && parts.length == 3) {
    return doc('photoStore/${parts[1]}/portfolio/${parts[2]}');
  }
  if (parts.first == 'references' && parts.length == 4) {
    return doc(
      'photoStore/${parts[1]}/references/${parts[2]}/images/${parts[3]}',
    );
  }
  throw ArgumentError('Invalid image path');
}

Future<Uint8List?> readPhoto(String path) async {
  if (!usePhotoDocuments) return storage.ref(path).getData(8388608);
  final image = await photoDocument(path).get();
  return (image['image'] as Blob).bytes;
}

class _PhotoState extends State<Photo> {
  late final bytes = cachedPhoto(widget.path);
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: bytes,
    builder: (_, s) => s.hasError
        ? note('Photo unavailable')
        : !s.hasData
        ? loading
        : GestureDetector(
            onTap: () => showDialog(
              context: context,
              builder: (_) => Dialog(
                child: InteractiveViewer(child: Image.memory(s.data!)),
              ),
            ),
            child: Image.memory(
              s.data!,
              cacheWidth: 720,
              fit: BoxFit.cover,
              errorBuilder: (_, e, st) => note('Invalid image'),
            ),
          ),
  );
}
