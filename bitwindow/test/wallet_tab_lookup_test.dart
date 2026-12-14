import 'package:bitwindow/pages/wallet/wallet_page.dart';
import 'package:bitwindow/utils/bitcoin_uri.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sail_ui/sail_ui.dart';
import 'package:get_it/get_it.dart';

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

  test('Classic lists every wallet tool as a tab, Paper Wallet last', () {
    expect(
      [for (final tab in walletTabs(classic: true)) tab.label],
      [
        'Overview',
        'Send',
        'Receive',
        'UTXOs',
        'Deniability',
        'Multisig Lounge',
        'BitDrive',
        WalletPage.consolidateSubtabLabel,
        'PSBT Signer',
        'Timestamp a File',
        'Paper Wallet',
      ],
    );
  });

  test('a Modern tab label finds its Classic name', () {
    final tabs = walletTabs(classic: true);

    expect(walletTabIndexForLabel(tabs, 'Checks')!.index, 10);
    expect(walletTabIndexForLabel(tabs, 'Timestamps')!.index, 9);
  });

  test('Modern keeps the tools in a Tools menu', () {
    final tabs = walletTabs(classic: false);
    final tools = tabs.last as MultiSelectTabItem;

    expect(tabs.length, 7);
    expect(tools.title, 'Tools');
    expect(
      [for (final item in tools.items) item.label],
      [
        'Deniability',
        WalletPage.consolidateSubtabLabel,
        'HD Wallet Explorer',
        'BitDrive',
        'Multisig Lounge',
        'Decode Transaction',
        'PSBT Signer',
        'Block Explorer',
      ],
    );
    final found = walletTabIndexForLabel(tabs, WalletPage.consolidateSubtabLabel)!;
    expect((found.index, found.subLabel), (6, WalletPage.consolidateSubtabLabel));
  });

  test('a top level tab has no item label, and a label no tab carries is not found', () {
    final found = walletTabIndexForLabel(walletTabs(classic: true), WalletPage.consolidateSubtabLabel)!;

    expect((found.index, found.subLabel), (7, null));
    expect(walletTabIndexForLabel(walletTabs(classic: true), 'Nothing'), isNull);
  });
}
