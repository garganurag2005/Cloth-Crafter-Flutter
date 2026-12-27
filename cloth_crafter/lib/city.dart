part of 'main.dart';

class CityField extends StatefulWidget {
  final String initial;
  final ValueChanged<String> changed;
  final bool suggest;
  final String label;
  const CityField({
    super.key,
    this.initial = '',
    required this.changed,
    this.suggest = false,
    this.label = 'City',
  });
  @override
  State<CityField> createState() => _CityState();
}

class _CityState extends State<CityField> {
  static const channel = MethodChannel('cloth/city');
  late final text = TextEditingController(text: widget.initial);
  bool busy = false;
  String? hint;
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  @override
  void initState() {
    super.initState();
    if (supported && widget.suggest && widget.initial.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          detect();
        }
      });
    }
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> detect() async {
    if (busy) return;
    final before = text.text;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Find your city?'),
        content: const Text(
          'Use your approximate location once to fill the city. Android looks up the place name. Cloth Crafter does not save coordinates. You can edit the city or enter it yourself.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Enter manually'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    setState(() {
      busy = true;
      hint = null;
    });
    try {
      final city = (await channel.invokeMethod<String>('city'))?.trim();
      if (!mounted || before != text.text) return;
      if (city == null || city.isEmpty) {
        throw PlatformException(code: 'unavailable');
      }
      text.value = TextEditingValue(
        text: city,
        selection: TextSelection.collapsed(offset: city.length),
      );
      widget.changed(city);
      hint = 'Check the city and edit if needed.';
    } on PlatformException catch (e) {
      hint = switch (e.code) {
        'denied' => 'Location permission declined. Enter the city manually.',
        'settings' =>
          'Allow Location in Android Settings → Apps → Cloth Crafter Online → Permissions, or enter the city manually.',
        'disabled' =>
          'Turn on Location in Android settings and try again, or type the city.',
        'busy' => 'A location request is already running.',
        _ =>
          'City unavailable. Check your connection and retry, or type the city.',
      };
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextFormField(
        controller: text,
        onChanged: (s) {
          widget.changed(s.trim());
          if (hint != null) setState(() => hint = null);
        },
        maxLength: 150,
        decoration: InputDecoration(labelText: widget.label, counterText: ''),
      ),
      if (supported)
        TextButton.icon(
          onPressed: busy ? null : detect,
          icon: busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
          label: Text(busy ? 'Finding city…' : 'Use my location'),
        ),
      if (hint != null)
        Text(hint!, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
