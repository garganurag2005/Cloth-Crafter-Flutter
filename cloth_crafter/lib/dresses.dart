part of 'main.dart';

class Dress {
  final String code, name, occasion, fabric, style, price, time, measure, care;
  const Dress(
    this.code,
    this.name,
    this.occasion,
    this.fabric,
    this.style,
    this.price,
    this.time,
    this.measure,
    this.care,
  );
  String get brief => '[CC-$code] $name • $style. Suggested fabric: $fabric.';
  Widget photo({int width = 840}) => Image.asset(
    'tool/dresses/$code.png',
    cacheWidth: width,
    fit: BoxFit.contain,
    semanticLabel: name,
  );
}

const dresses = [
  Dress(
    'anarkali',
    'Emerald Anarkali',
    'Festivals & sangeet',
    'Georgette with a soft cotton lining',
    'Emerald green, fitted bodice and flared panels',
    '1,500–3,000',
    '7–12',
    'Shoulder, bust, waist, sleeve and shoulder-to-hem length',
    'Dry clean embellished panels. Store folded.',
  ),
  Dress(
    'indigo',
    'Indigo dress',
    'Daywear & brunch',
    'Cotton or cotton voile',
    'Indigo blue, relaxed waist and flowing skirt',
    '700–1,400',
    '4–7',
    'Shoulder, bust, waist, hip and dress length',
    'Wash dark cotton separately in cold water. Dry in shade.',
  ),
  Dress(
    'lehenga',
    'Rose lehenga set',
    'Wedding & reception',
    'Silk blend with lining and a net dupatta',
    'Rose pink skirt, fitted blouse and dupatta',
    '3,000–6,000',
    '12–20',
    'Bust, shoulder, blouse length, waist, hip and waist-to-floor length with shoes',
    'Dry clean. Keep embroidery wrapped in muslin.',
  ),
  Dress(
    'satin',
    'Burgundy gown',
    'Evening & formal events',
    'Satin with lightweight lining',
    'Burgundy, shaped waist and full-length skirt',
    '1,800–3,500',
    '8–14',
    'Bust, waist, hip, shoulder to waist and full length with heels',
    'Check the fabric label. Steam gently from the reverse.',
  ),
];

class DressShelf extends StatelessWidget {
  final ValueChanged<Dress>? select;
  const DressShelf(this.select, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Dress inspiration', style: Theme.of(context).textTheme.titleLarge),
      const Text('Tap a sample for details and stitching estimates.'),
      SizedBox(
        height: 218,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: dresses.length,
          itemBuilder: (context, i) {
            final d = dresses[i];
            return SizedBox(
              width: 174,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => open(
                    context,
                    page(d.name, [
                      SizedBox(
                        height: 360,
                        child: InteractiveViewer(child: d.photo()),
                      ),
                      heading(d.name),
                      Text(d.occasion),
                      note(d.style),
                      Text('Suggested fabric • ${d.fabric}'),
                      note(
                        'Stitching only • ₹${d.price}\nEstimated time • ${d.time} days',
                      ),
                      const Text(
                        'Illustrative design and estimates. Fabric, trims and embroidery cost extra. Confirm price and delivery with your maker.',
                      ),
                      heading('Measurements'),
                      Text('${d.measure}. Specify cm or inches.'),
                      note('Care • ${d.care}'),
                      FilledButton(
                        onPressed: () {
                          select?.call(d);
                          context.pop();
                        },
                        child: Text(
                          select == null
                              ? 'Back to samples'
                              : 'Use this design',
                        ),
                      ),
                    ]),
                  ),
                  child: Column(
                    children: [
                      Expanded(child: d.photo(width: 360)),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          d.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}
