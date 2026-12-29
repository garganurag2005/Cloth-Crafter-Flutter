part of 'main.dart';

Widget profileForm(String role, Ref ref, Data p) {
  final provider = role != 'Customer';
  return Editor(
    'Your profile',
    {
      'name': role == 'Boutique' ? 'Boutique name' : 'Full name',
      'city': 'City',
      if (provider) ...{
        'shopAddress': 'Shop address (optional)',
        'skills': 'Skills & specialties',
        'experience': 'Experience',
        'services': 'Services offered',
        'prices': 'Price ranges by service (₹)',
      },
    },
    (d) => ref.set(d),
    initial: {'role': role, if (provider) 'available': true, ...p},
    photoPath: provider ? 'portfolio/${ref.id}' : null,
    onboarding: p.isEmpty,
  );
}

class Home extends StatefulWidget {
  final String role;
  final Data profile;
  final Ref profileRef;
  const Home(this.role, this.profile, this.profileRef, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final customer = widget.role == 'Customer',
        tailor = widget.role == 'Tailor';
    final tabs = {
      if (customer) 'Discover': Icons.explore_outlined,
      'Orders': Icons.inventory_2_outlined,
      if (!customer) ...{
        'Jobs': Icons.work_outline,
        'Applications': Icons.people_outline,
      },
    };
    final tab = tabs.keys.elementAt(index);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cloth Crafter'),
        actions: [
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => open(
              context,
              profileForm(widget.role, widget.profileRef, widget.profile),
            ),
            icon: const Icon(Icons.manage_accounts_outlined),
          ),
          logout(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: [
          for (final t in tabs.entries)
            NavigationDestination(icon: Icon(t.value), label: t.key),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${widget.role.toUpperCase()}   /   ${widget.profile['name']}',
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(
                      widget.profile['city']?.toString().trim().isNotEmpty ==
                              true
                          ? widget.profile['city']
                          : 'Set your city',
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!customer)
                          Text(
                            widget.profile['shopAddress']
                                        ?.toString()
                                        .trim()
                                        .isNotEmpty ==
                                    true
                                ? widget.profile['shopAddress']
                                : 'Add shop address for Google Maps',
                          ),
                        Text(
                          'Edit location',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(
                      context,
                      profileForm(
                        widget.role,
                        widget.profileRef,
                        widget.profile,
                      ),
                    ),
                  ),
                ),
                if (!customer && tab == 'Orders') const DressShelf(null),
                heading(switch (tab) {
                  'Discover' => 'Find your maker',
                  'Jobs' => tailor ? 'Find tailor work' : 'Your openings',
                  'Applications' =>
                    tailor ? 'Your applications' : 'Review applicants',
                  _ => customer ? 'Your orders' : 'Your workroom',
                }),
                if (tab == 'Orders')
                  watch(
                    db
                        .collection('orders')
                        .where(customer ? 'owner' : 'peer', isEqualTo: me)
                        .snapshots(),
                    (s) {
                      final count = s.docs
                          .where(
                            (d) => options(d['status'], customer).isNotEmpty,
                          )
                          .length;
                      return BrandPanel(
                        title: count == 0
                            ? 'All caught up'
                            : '$count awaiting your action',
                        subtitle: customer
                            ? 'Review quotes and follow each garment through delivery.'
                            : 'Send estimates and keep customers updated as you work.',
                        icon: Icons.assignment_outlined,
                      );
                    },
                  ),
                if (customer && tab == 'Orders')
                  TextButton(
                    onPressed: () => setState(() => index = 0),
                    child: const Text('Request a new outfit'),
                  ),
                if (!customer && tab == 'Orders')
                  OutlinedButton.icon(
                    onPressed: () => setState(() => index = 1),
                    icon: const Icon(Icons.work_outline),
                    label: Text(
                      tailor ? 'Explore boutique jobs' : 'Post or manage jobs',
                    ),
                  ),
                if (tab == 'Discover') Discover(widget.profile['name']),
                if (tab == 'Orders') threads(context, 'orders', customer),
                if (tab == 'Applications')
                  threads(context, 'applications', tailor),
                if (tab == 'Jobs') jobs(context, tailor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Discover extends StatefulWidget {
  final String customer;
  const Discover(this.customer, {super.key});
  @override
  State<Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<Discover> {
  Dress? selected;
  final filters = {'city': '', 'services': '', 'skills': ''};
  String type = 'All';
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      DressShelf((d) => setState(() => selected = d)),
      if (selected != null)
        ListTile(
          title: Text(selected!.name),
          subtitle: const Text("Choose a maker below to request this design."),
          trailing: IconButton(
            tooltip: "Clear design",
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => selected = null),
          ),
        ),
      Wrap(
        spacing: 8,
        children: [
          for (final label in ['All', 'Tailor', 'Boutique'])
            ChoiceChip(
              label: Text(label),
              selected: type == label,
              onSelected: (_) => setState(() => type = label),
            ),
        ],
      ),
      const SizedBox(height: 12),
      for (final e in {
        'city': 'City',
        'services': 'Service',
        'skills': 'Specialty',
      }.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: e.key == 'city'
              ? CityField(
                  initial: filters['city']!,
                  changed: (s) {
                    filters['city'] = s.trim().toLowerCase();
                    timer?.cancel();
                    timer = Timer(const Duration(milliseconds: 320), () {
                      if (mounted) setState(() {});
                    });
                  },
                )
              : TextField(
                  decoration: InputDecoration(
                    labelText: e.value,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (s) {
                    filters[e.key] = s.trim().toLowerCase();
                    timer?.cancel();
                    timer = Timer(const Duration(milliseconds: 320), () {
                      setState(() {});
                    });
                  },
                ),
        ),
      Paged(
        type == 'All'
            ? db.collection('providers')
            : db.collection('providers').where('role', isEqualTo: type),
        render: (snap) {
          final matches = snap.docs.where(
            (p) =>
                (type == 'All' || p['role'] == type) &&
                filters.entries.every(
                  (e) => p[e.key].toString().toLowerCase().contains(e.value),
                ),
          );
          return matches.isEmpty
              ? note(
                  'No matches in the loaded results. Try more results or broaden your search.',
                )
              : Column(
                  children: [
                    for (final p in matches)
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            if (p['photos'].isNotEmpty)
                              gallery('portfolio/${p.id}', [p['photos'].first])
                            else
                              const SizedBox(
                                height: 92,
                                child: Center(
                                  child: Icon(
                                    Icons.checkroom,
                                    size: 48,
                                    color: plum,
                                  ),
                                ),
                              ),
                            ListTile(
                              title: Text(p['name']),
                              subtitle: Text(
                                "${p['role']} • ${p['city']}\n${p['services']}\n${p['prices']}",
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => open(
                                context,
                                ProviderView(
                                  p.id,
                                  customer: widget.customer,
                                  design: selected,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
        },
      ),
    ],
  );
}

class ProviderView extends StatelessWidget {
  final String id;
  final String? customer;
  final Dress? design;
  const ProviderView(this.id, {this.customer, this.design, super.key});
  @override
  Widget build(BuildContext context) => page('Maker profile', [
    record(
      doc('providers/$id'),
      (p) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p['photos'].isNotEmpty) gallery('portfolio/$id', p['photos']),
          heading(p['name']),
          directions(p),
          Text("${p['role']} • ${p['city']}"),
          note("${p['skills']}\n${p['experience']}"),
          Text(p['services']),
          note(p['prices']),
          if (!p['available'])
            note('Currently unavailable')
          else if (customer != null)
            FilledButton(
              onPressed: () =>
                  open(context, request(id, p['name'], customer!, design)),
              child: Text(
                design == null ? 'Request a quote' : 'Request ${design!.name}',
              ),
            ),
          heading('Customer reviews'),
          listing(
            db.collection('reviews').where('peer', isEqualTo: id),
            (_, r) => ListTile(
              title: Text('★' * (r['stars'] as int)),
              subtitle: Text(r['text']),
            ),
            empty: 'No reviews yet.',
          ),
        ],
      ),
    ),
  ]);
}

Uri? mapDestination(Data p) {
  final address = (p['shopAddress'] as String?)?.trim() ?? '';
  if (address.isEmpty) return null;
  final city = p['city'].toString().trim();
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': address.toLowerCase().contains(city.toLowerCase())
        ? address
        : '$address, $city',
  });
}

Widget directions(Data p) {
  final uri = mapDestination(p);
  if (uri == null) {
    return note('Shop address not listed. Ask the maker before visiting.');
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SelectableText(p['shopAddress']),
      Builder(
        builder: (context) => OutlinedButton.icon(
          icon: const Icon(Icons.directions),
          label: const Text('Get directions'),
          onPressed: () async {
            if (kIsWeb) {
              launchWebMap(uri.toString());
              return;
            }
            try {
              await const MethodChannel(
                'cloth/maps',
              ).invokeMethod<void>('directions', uri.toString());
            } on PlatformException {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Open Google Maps or a browser and enter the shop address.',
                    ),
                  ),
                );
              }
            }
          },
        ),
      ),
    ],
  );
}
