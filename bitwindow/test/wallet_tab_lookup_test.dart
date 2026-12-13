import 'package:bitwindow/pages/wallet/advanced_page.dart';
import 'package:bitwindow/pages/wallet/wallet_consolidate.dart';
import 'package:bitwindow/pages/wallet/wallet_page.dart';
import 'package:bitwindow/utils/bitcoin_uri.dart';
import 'package:bitwindow/widgets/no_wallet_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/sail_ui.dart';

import 'test_utils.dart';

class _NoWallet extends ChangeNotifier implements WalletReaderProvider {
  @override
  bool get hasNoWallet => true;

  @override
  String? get activeWalletId => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<String> _subtabs(WidgetTester tester) => [
  for (final tab in tester.widget<InlineTabBar>(find.byType(InlineTabBar).first).tabs) tab.label,
];

void main() {
  tearDown(() async => GetIt.I.reset());

  testWidgets('a tab asked for before the page mounts waits for it', (tester) async {
    // The command bar and the menu can pick a tab while the wallet route has
    // never built, and the tab bar has no state to set.
    expect(WalletPage.tabKey.currentState, isNull);

    WalletPage.openSubtab('Send');

    expect(WalletPage.pendingSubtab, 'Send');
  });

  test('a URI sent before the send form exists waits for it', () {
    final uri = BitcoinURI.parse('bitcoin:bc1qar0srrr7xfkvy5l643lydnw9re59gtzzwf5mdq?amount=0.001');

    WalletPage.handleBitcoinURI(uri);

    expect(WalletPage.pendingBitcoinURI, same(uri));
  });

  group('Advanced tab', () {
    setUp(() => GetIt.I.registerSingleton<WalletReaderProvider>(_NoWallet()));

    testWidgets('Deniability, Consolidate, Multisig Lounge, then BitDrive', (tester) async {
      await tester.pumpSailPage(const AdvancedPage());
      await tester.pump();

      expect(_subtabs(tester), ['Deniability', 'Consolidate', 'Multisig Lounge', 'BitDrive']);
      expect(find.byType(NoWalletCard), findsOneWidget);
    });

    testWidgets('a tab asked for before the page mounts opens as it arrives', (tester) async {
      expect(AdvancedPage.tabKey.currentState, isNull);
      AdvancedPage.openSubtab(AdvancedPage.consolidateSubtabLabel);
      expect(AdvancedPage.pendingSubtab, AdvancedPage.consolidateSubtabLabel);

      await tester.pumpSailPage(const AdvancedPage());
      await tester.pump();

      expect(AdvancedPage.pendingSubtab, isNull);
      expect(find.byWidgetPredicate((w) => w is NoWalletGate && w.child is ConsolidateTab), findsOneWidget);
    });
  });
}
