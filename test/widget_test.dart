import 'package:flutter_test/flutter_test.dart';

import 'package:tos_decor/api.dart';

void main() {
  test('money and riel are formatted like the website', () {
    app.settings = {'exchange_rate': 4100};
    expect(app.money(12.5), '\$12.50');
    expect(app.money('1234.5'), '\$1,234.50');
    expect(app.riel(12.5), '៛51,300');
  });
}
