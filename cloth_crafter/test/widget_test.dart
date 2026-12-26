import 'package:cloth_crafter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('order decisions depend on role and current state', () {
    expect(options('Requested', true), isEmpty);
    expect(options('Quoted', true), ['Confirmed', 'Quote declined']);
    expect(options('Confirmed', false), ['In progress']);
    expect(options('Delivered', false), isEmpty);
  });
  test('only boutique can decide', () {
    expect(options('Applied', true), isEmpty);
    expect(options('Shortlisted', false), ['Hired', 'Rejected']);
    expect(options('Hired', false), isEmpty);
  });
}
