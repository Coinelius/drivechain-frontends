import 'dart:io';

import 'package:bitwindow/pages/wallet/wallet_receive.dart';
import 'package:bitwindow/providers/transactions_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/sail_ui.dart';
import 'package:sidechain_core/gen/walletmanager/v1/walletmanager.pb.dart' as wmpb;

import 'test_utils.dart';

const _segwit = wmpb.AddressType.ADDRESS_TYPE_SEGWIT;
const _taproot = wmpb.AddressType.ADDRESS_TYPE_TAPROOT;
const _legacy = wmpb.AddressType.ADDRESS_TYPE_LEGACY;

class _Reader extends WalletReaderProvider {
  _Reader(List<wmpb.AddressType> types) : super(Directory.systemTemp) {
    wallets = [
      WalletData(
        version: 1,
        master: MasterWallet(mnemonic: '', seedHex: '', masterKey: '', chainCode: ''),
        l1: L1Wallet(mnemonic: ''),
        sidechains: [],
        id: 'wallet-1',
        name: 'Spending',
        gradient: WalletGradient.fromWalletId('wallet-1'),
        createdAt: DateTime(2026, 12, 13),
        walletType: BinaryType.BINARY_TYPE_BITCOIND,
        receiveAddressTypes: types,
      ),
    ];
    activeWalletId = 'wallet-1';
  }
}

void main() {
  Future<TransactionProvider> setUp(WidgetTester tester, SailThemeStyle style, List<wmpb.AddressType> types) async {
    await GetIt.I.reset();
    await tester.pumpSailPage(const SizedBox(), style: style);
    GetIt.I.registerSingleton<WalletReaderProvider>(_Reader(types));
    final provider = TransactionProvider();
    addTearDown(provider.dispose);
    return provider;
  }

  testWidgets('Classic receives on a legacy address by default', (tester) async {
    final provider = await setUp(tester, SailThemeStyle.classic, const [_segwit, _taproot, _legacy]);

    expect(provider.addressType, _legacy);
  });

  testWidgets('Modern keeps the wallet\'s own kind', (tester) async {
    final provider = await setUp(tester, SailThemeStyle.bitwindowV2, const [_segwit, _taproot, _legacy]);

    expect(provider.addressType, _segwit);
  });

  testWidgets('Classic keeps the wallet\'s kind when the wallet derives no legacy address', (tester) async {
    final provider = await setUp(tester, SailThemeStyle.classic, const [_taproot]);

    expect(provider.addressType, _taproot);
  });

  testWidgets('a picked kind wins over the default', (tester) async {
    final provider = await setUp(tester, SailThemeStyle.classic, const [_segwit, _taproot, _legacy]);
    await provider.setAddressType(_taproot);

    expect(provider.addressType, _taproot);
  });

  testWidgets('Classic lists Legacy, SegWit, Taproot; Modern keeps the wallet order', (tester) async {
    var provider = await setUp(tester, SailThemeStyle.classic, const [_taproot, _segwit, _legacy]);
    expect(provider.addressTypes, [_legacy, _segwit, _taproot]);

    provider = await setUp(tester, SailThemeStyle.bitwindowV2, const [_taproot, _segwit, _legacy]);
    expect(provider.addressTypes, [_taproot, _segwit, _legacy]);
  });

  test('the dropdown names a legacy address', () {
    expect(addressTypeLabel(_legacy), 'Legacy (1…)');
  });
}
