import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/heard_words.dart';

void main() {
  test('puts misheard prayer names right', () {
    expect(fixHeard('انا ماصلتش ولا الظهر ولا الفقر وياريت'), 'انا ماصلتش ولا الظهر ولا الفجر وياريت');
    expect(fixHeard('صليت الفكر والعصير وقريت صفحتين'), 'صليت الفجر والعصر وقريت صفحتين');
    expect(fixHeard('هصلي المغربي كمان العشة'), 'هصلي المغرب كمان العشا');
  });

  test('leaves everything else alone', () {
    for (final s in [
      'شربت العصير وجبت العشا',
      'صليت العصر وشربت العصير',
      'الفقر صعب',
      'وصلت القصر بدري',
      'صليت الضهر والفطار كان حلو',
      'صليت في البيت والفكرة عجبتني',
      '',
    ]) {
      expect(fixHeard(s), s);
    }
  });
}
