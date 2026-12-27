import 'package:flutter_test/flutter_test.dart';
import 'package:hinata/gate/ev_smoother.dart';

void main() {
  test('最初の値はそのまま、次からは係数の分だけ近づく', () {
    final smoother = EvSmoother();
    expect(smoother.add(5, smoothing: 0.3), 5);
    expect(smoother.add(15, smoothing: 0.3), closeTo(8, 1e-9));
    expect(smoother.add(15, smoothing: 0.3), closeTo(10.1, 1e-9));
  });

  test('resetすると前の明るさを引きずらない', () {
    final smoother = EvSmoother()..add(15, smoothing: 0.3);
    smoother.reset();
    expect(smoother.value, isNull);
    expect(smoother.add(4, smoothing: 0.3), 4);
  });
}
