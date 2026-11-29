import 'package:cryptavault_mobile/services/share_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('server share links', () {
    const serverUrl =
        'https://cryptavault.dhruvmulani.com/#/s/ObbVdbivNh4dNdFlHfWRf2Wm670kFooP';

    test(
      'keeps exactly one hash separator and puts client data in fragment',
      () {
        final link = buildShareLink(
          serverUrl,
          keyB64Url: 'raw-key',
          name: 'CryptaVault Test.txt',
          type: 'text/plain',
          size: 135,
          hash: 'abc123',
        );

        expect(link.split('#').length, 2, reason: link);
        expect(
          link.startsWith('https://cryptavault.dhruvmulani.com/#/s/'),
          isTrue,
        );
        expect(link, contains('k=raw-key'));
        expect(link, contains('n=CryptaVault+Test.txt'));
        expect(link, contains('h=abc123'));
        expect(link, isNot(contains('raw-key=')));

        final parsed = parseServerShareLink(link);
        expect(parsed.token, 'ObbVdbivNh4dNdFlHfWRf2Wm670kFooP');
        expect(parsed.keyB64Url, 'raw-key');
        expect(parsed.name, 'CryptaVault Test.txt');
      },
    );

    test('normalises localhost links to the public origin', () {
      final link = buildShareLink(
        'http://localhost:3000/#/s/token123',
        keyB64Url: 'k',
      );
      expect(
        link,
        startsWith('https://cryptavault.dhruvmulani.com/#/s/token123'),
      );
    });
  });
}
