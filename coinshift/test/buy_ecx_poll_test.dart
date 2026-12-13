import 'dart:async';

import 'package:coinshift/pages/tabs/buy_ecx_page.dart';
import 'package:coinshift/widgets/swap/swap_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:sail_ui/sail_ui.dart';
import 'package:sidechain_core/mocks/mocks.dart';

import 'swap_fixture.dart';
import 'test_utils.dart';

const _poll = Duration(seconds: 5);
final _id = swapId(9);

Future<void> _open(WidgetTester tester) async {
  await tester.pumpSailPage(const BuyEcxPage());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(find.text('09090909…:0'));
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) async {
  await tester.pump(_poll);
  await tester.pump(const Duration(milliseconds: 50));
}

SwapReservation _res(SwapReservationState state, {int confirmations = 0, bool proven = true}) =>
    mockSwapReservation(_id, state: state, confirmations: confirmations, proven: proven);

/// Holds each payment-instructions read until the test completes it.
class _HeldRPC extends MockCoinShiftRPC {
  final reads = <Completer<SwapPaymentInstructions>>[];

  @override
  Future<SwapPaymentInstructions> getSwapPaymentInstructions(String id, {int? realBtcTip, bool? rush}) {
    final read = Completer<SwapPaymentInstructions>();
    reads.add(read);
    return read.future;
  }
}

void main() {
  test('an older instructions read that ends last never brings the address back', () async {
    await GetIt.I.reset();
    final rpc = _HeldRPC()
      ..swapReservations = [mockSwapReservation(_id)]
      ..swapHistory = [mockSwapHistoryEntry(_id)];
    GetIt.I.registerSingleton<CoinShiftRPC>(rpc);
    final model = BuyEcxViewModel();
    addTearDown(model.dispose);
    await model.refresh();

    final older = model.select(_id);
    final newer = model.refresh();
    for (var i = 0; i < 100 && rpc.reads.length < 2; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(rpc.reads, hasLength(2));
    rpc.reads[1].complete(mockSwapPaymentInstructions(_id, safeToPay: false));
    await newer;
    rpc.reads[0].complete(mockSwapPaymentInstructions(_id));
    await older;
    expect(model.instructions?.safeToPay, isFalse);
    expect(model.instructions?.address, isNull);
  });

  testWidgets('the address disappears on the poll after safe_to_pay turns false', (tester) async {
    final rpc = await setUpSwaps();
    rpc.swapReservations = [mockSwapReservation(_id)];
    rpc.swapHistory = [mockSwapHistoryEntry(_id)];
    final paid = SwapBtcOutPoint(txid: 'ef' * 32, vout: 0);
    rpc.instructionPolls[_id] = [
      mockSwapPaymentInstructions(_id),
      mockSwapPaymentInstructions(
        _id,
        safeToPay: false,
        reason: 'CoinShift is 2 BTC blocks behind; relay headers first',
      ),
      mockSwapPaymentInstructions(_id, safeToPay: false, reason: 'already paid in $paid', paid: paid),
    ];
    await _open(tester);
    expect(find.text(mockSwapAddress), findsOneWidget);
    expect(find.text('pay now'), findsOneWidget);

    await _next(tester);
    expect(find.text(mockSwapAddress), findsNothing);
    expect(find.text('CoinShift is 2 BTC blocks behind; relay headers first'), findsOneWidget);
    expect(find.text('relay BTC headers'), findsOneWidget);

    await _next(tester);
    expect(find.textContaining('bcrt1p'), findsNothing);
    expect(
      find.text(
        'paid in $paid: the proof is sent automatically once the payment is in a BTC block CoinShift has; '
        'on regtest, use "Mine 1 BTC block and relay"',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('paid in '), findsOneWidget, reason: 'the already-paid reason is not repeated');
  });

  testWidgets('a paid reservation still shows a different not-safe reason', (tester) async {
    final rpc = await setUpSwaps();
    rpc.swapReservations = [mockSwapReservation(_id)];
    rpc.swapHistory = [mockSwapHistoryEntry(_id)];
    final paid = SwapBtcOutPoint(txid: 'ef' * 32, vout: 1);
    const behind = 'CoinShift is 2 BTC blocks behind; relay headers first';
    rpc.instructionPolls[_id] = [mockSwapPaymentInstructions(_id, safeToPay: false, reason: behind, paid: paid)];
    await _open(tester);
    expect(find.text(behind), findsOneWidget);
    expect(find.textContaining('paid in ${'ef' * 32}:1: '), findsOneWidget);
  });

  testWidgets('history states move proven 1/3, 2/3, final, paid out', (tester) async {
    final rpc = await setUpSwaps();
    rpc.historyPolls = [
      [mockSwapHistoryEntry(_id, status: SwapHistoryStatus.proven, confirmations: 1)],
      [mockSwapHistoryEntry(_id, status: SwapHistoryStatus.proven, confirmations: 2)],
      [mockSwapHistoryEntry(_id, status: SwapHistoryStatus.finalized)],
      [mockSwapHistoryEntry(_id, status: SwapHistoryStatus.paidOut)],
    ];
    await _open(tester);
    expect(find.text('Proven (1 of 3 confirmations)'), findsOneWidget);
    expect(find.textContaining('proven (1 of 3): final after 3 confirmations'), findsOneWidget);

    await _next(tester);
    expect(find.text('Proven (2 of 3 confirmations)'), findsOneWidget);
    expect(find.textContaining('proven (2 of 3)'), findsOneWidget);

    await _next(tester);
    expect(find.text('final: the payout is yours; a BTC reorg can no longer change it'), findsOneWidget);

    await _next(tester);
    expect(find.text('Paid out'), findsOneWidget);
    expect(find.text('paid out'), findsOneWidget);
  });

  testWidgets('state moves proven, not proven, proven again; final stays final when the block leaves', (tester) async {
    final rpc = await setUpSwaps();
    rpc.swapHistory = [mockSwapHistoryEntry(_id, status: SwapHistoryStatus.proven, confirmations: 1)];
    rpc.reservationPolls = [
      [_res(SwapReservationState.proven, confirmations: 1)],
      [_res(SwapReservationState.notProven, proven: false)],
      [_res(SwapReservationState.proven, confirmations: 1)],
      [_res(SwapReservationState.finalized, confirmations: 3)],
      [_res(SwapReservationState.finalized, proven: false)],
    ];
    await _open(tester);
    expect(find.textContaining('proven (1 of 3)'), findsOneWidget);

    await _next(tester);
    expect(find.text('Not proven'), findsOneWidget);
    expect(
      find.text('not proven: the BTC block was replaced before finality; a new proof is submitted automatically'),
      findsOneWidget,
    );

    await _next(tester);
    expect(find.text('Proven (1 of 3 confirmations)'), findsOneWidget);

    await _next(tester);
    expect(find.text('Final'), findsOneWidget);

    await _next(tester);
    expect(find.text('Final'), findsOneWidget);
    expect(find.text('final: the payout is yours; a BTC reorg can no longer change it'), findsOneWidget);
  });

  group('swap errors show in words', () {
    for (final (error, text) in [
      (
        'BTC block not in CoinShift yet: the wallet relays the headers and proves on its own (§7.3)',
        'BTC block not in CoinShift yet: the wallet relays the headers and proves on its own',
      ),
      ('payout locked: 1 of 3 confirmations', 'payout unlocks (final) after 2 more BTC confirmations'),
      ('the swap is final (since L2 block 7)', 'this swap is final; nothing can change it'),
      (
        'swap output ${'ef' * 32}:0 is not in the UTXO set (spent or unknown)',
        'swap output ${'ef' * 32}:0 is not in the UTXO set (spent or unknown)',
      ),
      ('[unknown] rpc error -1: utxo regular ${'ef' * 32} 0 doesn\'t exist', 'utxo ${'ef' * 32}:0 doesn\'t exist'),
      (
        '[unknown] rpc error -1: offer ${'ef' * 32}:0 is reserved by $_id: wait for the swap to end',
        'offer ${'ef' * 32}:0 is reserved by $_id: wait for the swap to end',
      ),
    ]) {
      testWidgets(text, (tester) async {
        final rpc = await setUpSwaps();
        rpc.swapReservations = [mockSwapReservation(_id)];
        rpc.swapHistory = [mockSwapHistoryEntry(_id, paid: SwapBtcOutPoint(txid: 'cd' * 32, vout: 1))];
        rpc.swapErrors['swap_prove'] = Exception(error);
        await _open(tester);
        await tester.tap(find.text('Prove'));
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget);
      });
    }
  });

  test('the status line names the next action for each status', () {
    SwapRowView row(SwapHistoryStatus status, {SwapBtcOutPoint? paid}) => SwapRowView(
      entry: mockSwapHistoryEntry(_id, status: status, confirmations: 1, paid: paid),
    );
    SwapPaymentInstructions instr({
      bool safe = false,
      String? reason,
      int burials = 3,
      int? guest,
      SwapBtcOutPoint? paid,
    }) => SwapPaymentInstructions(
      id: _id,
      safeToPay: safe,
      reason: reason,
      btcSats: 50000,
      payDeadline: 120,
      timeoutAt: 121,
      btcTipL2: 110,
      btcTipGuest: guest,
      l2Burials: burials,
      l2BurialsNeeded: 3,
      paid: paid,
    );
    final paid = SwapBtcOutPoint(txid: 'ab' * 32, vout: 0);
    final reserved = row(SwapHistoryStatus.reserved);

    expect(
      swapNextAction(reserved, instr(reason: 'wait 2 more L2 blocks (or use rush)', burials: 1)),
      'wait 2 more L2 blocks (or rush)',
    );
    expect(swapNextAction(reserved, instr(safe: true)), 'pay now');
    const auto = 'the proof is sent automatically once the payment is in a BTC block CoinShift has';
    expect(swapNextAction(reserved, instr(paid: paid, guest: 110)), 'paid in ${'ab' * 32}:0: $auto');
    expect(
      swapNextAction(reserved, instr(paid: paid, guest: 110), regtest: true),
      'paid in $paid: $auto; on regtest, use "Mine 1 BTC block and relay"',
    );
    expect(
      swapNextAction(reserved, instr(paid: paid, guest: 110), manualTip: true),
      'already paid in ${'ab' * 32}:0: prove',
    );
    expect(
      swapNextAction(reserved, instr(paid: paid, guest: 112)),
      'paid in $paid: $auto',
      reason: 'the guest is ahead, but the payment may still be only in the BTC mempool',
    );
    expect(swapNextAction(reserved, instr(paid: paid)), 'already paid in $paid: prove');
    expect(
      swapNextAction(reserved, instr(reason: 'CoinShift is 2 BTC blocks behind; relay headers first')),
      'relay BTC headers',
    );
    expect(swapNextAction(row(SwapHistoryStatus.proving), null), 'proving: wait for the next L2 block');
    expect(
      swapNextAction(row(SwapHistoryStatus.proven), null),
      'proven (1 of 3): final after 3 confirmations; until then a BTC reorg can undo the proof',
    );
    expect(swapNextAction(row(SwapHistoryStatus.notProven), null), startsWith('not proven: '));
    expect(
      swapNextAction(row(SwapHistoryStatus.finalized), null),
      'final: the payout is yours; a BTC reorg can no longer change it',
    );
    expect(swapNextAction(row(SwapHistoryStatus.paidOut), null), 'paid out');
    expect(swapNextAction(row(SwapHistoryStatus.reclaimed), null), 'reclaimed by the maker');
    expect(swapNextAction(row(SwapHistoryStatus.pendingL2), null), startsWith('wait for the next L2 block'));
  });
}
