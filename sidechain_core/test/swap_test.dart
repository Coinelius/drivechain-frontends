import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';
import 'package:sidechain_core/mocks/mocks.dart';
import 'package:sidechain_core/sidechain_core.dart';

const _pubkey = '02cb7d1b1d1e1c8b5d1f0ab9a7e4c1b9a1d6b3f0e5c2a7d4b1e8f5a2c9d6e3f0a7';
const _txid = 'ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12cd34ef56ab12';

final _terms = {
  'account': {'pubkey': _pubkey, 'chain_code': '33' * 32},
  'btc_sats': 50000,
  'bond_sats': 1000,
  'window': 10,
  'min_confs': 3,
  'reserve_until': 210,
};

Map<String, dynamic> _offer({String state = 'offered'}) => {
  'id': '$_txid:0',
  'maker': 'maker_addr',
  'escrow_sats': 100000,
  'terms': _terms,
  'next_child': 0,
  'mine': true,
  'state': state,
  'l2_burials': 3,
  'dust_warning': false,
  'address_in_use': false,
};

Map<String, dynamic> _proof({bool proven = true, int confirmations = 1, bool isFinal = false}) => {
  'btc_block': 'bb' * 32,
  'btc_height': 113,
  'btc_txid': 'cc' * 32,
  'vout': 1,
  'paid_btc_sats': 50000,
  'late': false,
  'proven': proven,
  'confirmations': confirmations,
  'min_confs': 3,
  'final': isFinal,
  'final_l2': isFinal ? 40 : null,
  'amount_sats': 100000,
  'prove_fee_left_sats': 0,
};

Map<String, dynamic> _reservation({String state = 'reserved', Map<String, dynamic>? proof, List<String>? roles}) => {
  'id': 'cd${'0' * 62}:0',
  'offer_account': _pubkey,
  'maker': 'maker_addr',
  'payout': 'payout_addr',
  'escrow_sats': 100000,
  'terms': _terms,
  'child': 0,
  'reserved_tip': 110,
  'pay_deadline': 120,
  'timeout_at': 121,
  'max_prove_fee_sats': 1000,
  'state': state,
  'proof': proof,
  'reclaimable': false,
  'watch_address': 'bcrt1pwatch',
  'btc_tip_l2': 110,
  'btc_tip_guest': 110,
  'l2_burials': 3,
  'roles': roles ?? ['maker', 'taker'],
};

Map<String, dynamic> _history({String status = 'reserved', int? confirmations, List<String>? roles}) => {
  'id': 'cd${'0' * 62}:0',
  'roles': roles ?? ['taker'],
  'escrow_sats': 100000,
  'terms': _terms,
  'child': 0,
  'reserved_tip': 110,
  'pay_deadline': 120,
  'timeout_at': 121,
  'status': status,
  'confirmations': confirmations,
  'min_confs': 3,
  'late': false,
  'final_l2': null,
  'paid': {'txid': 'dd' * 32, 'vout': 1},
  'outcome_txid': null,
  'watch_address': null,
};

SwapOffer _mockOffer(String id) =>
    SwapOffer(id: id, maker: mockSwapMaker, escrowSats: 100000, terms: mockSwapTerms(), mine: true, l2Burials: 3);

Matcher _says(String text) => predicate((Object e) => e.toString().contains(text), 'says "$text"');

/// A CoinShift node that answers every call with [answer] and records the call.
class _RawCoinShift extends CoinShiftLive {
  final Object? answer;
  final calls = <List<Object?>>[];

  _RawCoinShift(this.answer);

  @override
  Future<dynamic> callRAW(String method, [dynamic params]) async {
    calls.add([method, params]);
    return answer;
  }
}

void main() {
  group('fromJson', () {
    test('SwapOffer reads the node example', () {
      final o = SwapOffer.fromJson(_offer());
      expect(o.id, '$_txid:0');
      expect(o.shortId, 'ab12cd34…:0');
      expect(o.maker, 'maker_addr');
      expect(o.escrowSats, 100000);
      expect(o.terms.account.pubkey, _pubkey);
      expect(o.terms.account.chainCode, '33' * 32);
      expect(o.terms.btcSats, 50000);
      expect(o.terms.bondSats, 1000);
      expect(o.terms.window, 10);
      expect(o.terms.minConfs, 3);
      expect(o.terms.reserveUntil, 210);
      expect(o.mine, isTrue);
      expect(o.isMaker, isTrue);
      expect(o.l2Burials, 3);
      expect(o.dustWarning, isFalse);
      expect(o.addressInUse, isFalse);
      expect(o.priceBtcPerEcx, 0.5);
      expect(o.bondPercent, 1.0);
      expect(o.displayState, 'Offered');
      expect(SwapOffer.fromJson(_offer(state: 'expired')).displayState, 'Expired');
    });

    test('SwapReservation reads the node example with a proof', () {
      final r = SwapReservation.fromJson(_reservation(state: 'proven', proof: _proof()));
      expect(r.offerAccount, _pubkey);
      expect(r.payout, 'payout_addr');
      expect(r.reservedTip, 110);
      expect(r.payDeadline, 120);
      expect(r.timeoutAt, 121);
      expect(r.maxProveFeeSats, 1000);
      expect(r.state, SwapReservationState.proven);
      expect(r.watchAddress, 'bcrt1pwatch');
      expect(r.btcTipL2, 110);
      expect(r.btcTipGuest, 110);
      expect(r.isMaker, isTrue);
      expect(r.isTaker, isTrue);
      final p = r.proof!;
      expect(p.btcBlock, 'bb' * 32);
      expect(p.btcHeight, 113);
      expect(p.btcTxid, 'cc' * 32);
      expect(p.vout, 1);
      expect(p.paidBtcSats, 50000);
      expect(p.proven, isTrue);
      expect(p.confirmations, 1);
      expect(p.minConfs, 3);
      expect(p.isFinal, isFalse);
      expect(p.finalL2, isNull);
      expect(p.amountSats, 100000);
    });

    test('SwapPaymentInstructions reads the node example', () {
      final i = SwapPaymentInstructions.fromJson({
        'id': 'cd:0',
        'safe_to_pay': true,
        'reason': null,
        'rush': false,
        'warning': null,
        'address': 'bcrt1paddr',
        'btc_sats': 50000,
        'pay_deadline': 120,
        'timeout_at': 121,
        'btc_tip_l2': 110,
        'btc_tip_guest': null,
        'blocks_left': 10,
        'min_confs': 3,
        'l2_burials': 3,
        'l2_burials_needed': 3,
        'paid': {'txid': 'ee', 'vout': 1},
      });
      expect(i.safeToPay, isTrue);
      expect(i.address, 'bcrt1paddr');
      expect(i.btcSats, 50000);
      expect(i.timeoutAt, 121);
      expect(i.btcTipGuest, isNull);
      expect(i.blocksLeft, 10);
      expect(i.l2BurialsNeeded, 3);
      expect(i.paid.toString(), 'ee:1');
    });

    test('SwapHistoryEntry reads the node example', () {
      final h = SwapHistoryEntry.fromJson(_history(status: 'proven', confirmations: 1));
      expect(h.status, SwapHistoryStatus.proven);
      expect(h.isTaker, isTrue);
      expect(h.isMaker, isFalse);
      expect(h.confirmations, 1);
      expect(h.paid!.txid, 'dd' * 32);
      expect(h.outcomeTxid, isNull);
      expect(h.watchAddress, isNull);
      expect(h.timeoutAt, 121);
    });

    test('SwapBtcBalance reads offers and payments', () {
      final b = SwapBtcBalance.fromJson({
        'network': 'regtest',
        'received_sats': 50000,
        'pending_sats': 0,
        'offers': [
          {
            'account_index': 0,
            'account_key': _pubkey,
            'offer_ids': ['$_txid:0'],
            'received_sats': 50000,
            'pending_sats': 0,
            'exported': false,
            'payments': [
              {
                'id': 'cd:0',
                'btc_txid': 'ff',
                'vout': 1,
                'sats': 50000,
                'btc_block': 'bb',
                'confirmations': 3,
                'min_confs': 3,
                'state': 'received',
              },
            ],
          },
        ],
      });
      expect(b.network, 'regtest');
      expect(b.receivedSats, 50000);
      final o = b.offers.single;
      expect(o.accountKey, _pubkey);
      expect(o.offerIds, ['$_txid:0']);
      expect(o.payments.single.state, SwapBtcPaymentState.received);
      expect(o.payments.single.confirmations, 3);
    });

    test('SwapBtcPayment reads every state, an unknown one as unknown', () {
      SwapBtcPaymentState state(Object? s) => SwapBtcPayment.fromJson({'id': 'cd:0', 'state': s}).state;
      expect(
        [
          for (final s in ['received', 'pending', 'not_proven', 'reclaimed', 'later', null]) state(s),
        ],
        [
          SwapBtcPaymentState.received,
          SwapBtcPaymentState.pending,
          SwapBtcPaymentState.notProven,
          SwapBtcPaymentState.reclaimed,
          SwapBtcPaymentState.unknown,
          SwapBtcPaymentState.unknown,
        ],
      );
    });

    test('SwapDescriptorExport reads the range and addresses', () {
      final e = SwapDescriptorExport.fromJson({
        'account_index': 0,
        'descriptor': 'tr([1a2b3c4d/86h/1h/1015h/0h]tprv/*)#xxxxxxxx',
        'range': [0, 1],
        'timestamp': 1765400000,
        'network': 'regtest',
        'addresses': [
          {'child': 0, 'address': 'bcrt1p0', 'id': 'cd:0', 'paid_sats': 50000},
          {'child': 1, 'address': 'bcrt1p1', 'id': null, 'paid_sats': null},
        ],
        'core_import': '[{"desc":"x"}]',
        'warning': 'private key',
      });
      expect(e.rangeStart, 0);
      expect(e.rangeEnd, 1);
      expect(e.timestamp, 1765400000);
      expect(e.addresses[0].paidSats, 50000);
      expect(e.addresses[1].id, isNull);
      expect(e.coreImport, '[{"desc":"x"}]');
      expect(e.warning, 'private key');
    });

    test('SwapParams reads ranges', () {
      final p = SwapParams.fromJson({
        'network': 'regtest',
        'hrp': 'bcrt',
        'min_confs': [1, 10],
        'default_min_confs': 3,
        'window': [2, 20],
        'default_window': 10,
        'min_pay_window': 1,
        'reserve_slack': 6,
        'max_prove_fee_cap_sats': 10000,
        'max_proof_bytes': 65536,
        'max_tip_lag': 1,
        'l2_burials': 3,
        'default_lifetime': 100,
        'dust_sats': 330,
        'pay_margin': 2,
      });
      expect(p.minConfsMin, 1);
      expect(p.minConfsMax, 10);
      expect(p.windowMin, 2);
      expect(p.windowMax, 20);
      expect(p.dustSats, 330);
      expect(p.isRegtest, isTrue);
      expect(p.hrp, SwapParams.regtest.hrp);
      expect(p.payMargin, SwapParams.regtest.payMargin);
    });

    test('tx results read a null id', () {
      expect(SwapTxResult.fromJson({'txid': 'aa', 'id': null}).id, isNull);
      expect(SwapTxResult.fromJson({'txid': 'aa', 'id': 'aa:0'}).id, 'aa:0');
      final g = SwapGuestTxResult.fromJson({'txid': 'bb', 'sats': 50000});
      expect((g.txid, g.sats), ('bb', 50000));
    });

    test('unknown kinds and fields never throw', () {
      final o = SwapOffer.fromJson({..._offer(state: 'paused'), 'extra': 1, 'terms': 'garbage'});
      expect(o.state, SwapOfferState.unknown);
      expect(o.priceBtcPerEcx, 0);
      final r = SwapReservation.fromJson({
        ..._reservation(state: 'frozen', roles: ['maker', 'arbiter']),
      });
      expect(r.state, SwapReservationState.unknown);
      expect(r.roles, {SwapRole.maker});
      expect(SwapHistoryEntry.fromJson(_history(status: 'later')).status, SwapHistoryStatus.unknown);
      expect(SwapBtcBalance.fromJson({}).offers, isEmpty);
      expect(SwapOffer.fromJson({}).escrowSats, 0);
      expect(SwapOffer.fromJson({}).bondPercent, 0);
    });
  });

  group('displayState', () {
    test('every reservation state', () {
      String label(String state, {Map<String, dynamic>? proof}) =>
          SwapReservation.fromJson(_reservation(state: state, proof: proof)).displayState;
      expect(label('reserved'), 'Reserved');
      expect(label('proven', proof: _proof(confirmations: 1)), 'Proven (1 of 3 confirmations)');
      expect(label('proven', proof: _proof(confirmations: 2)), 'Proven (2 of 3 confirmations)');
      expect(label('not_proven', proof: _proof(proven: false, confirmations: 0)), 'Not proven');
      expect(label('final', proof: _proof(confirmations: 3, isFinal: true)), 'Final');
      final reorged = SwapReservation.fromJson(
        _reservation(state: 'final', proof: _proof(proven: false, confirmations: 0, isFinal: true)),
      );
      expect(reorged.displayState, 'Final', reason: 'final stays final when the block leaves the best chain');
      expect(reorged.state, SwapReservationState.finalized);
    });

    test('every history status', () {
      String label(String status, {int? confirmations}) =>
          SwapHistoryEntry.fromJson(_history(status: status, confirmations: confirmations)).displayState;
      expect(label('pending_l2'), 'Reserving');
      expect(label('reserved'), 'Reserved');
      expect(label('proving'), 'Proving');
      expect(label('proven', confirmations: 1), 'Proven (1 of 3 confirmations)');
      expect(label('not_proven'), 'Not proven');
      expect(label('final'), 'Final');
      expect(label('paid_out'), 'Paid out');
      expect(label('reclaimed'), 'Reclaimed');
      expect(label('gone'), 'Gone');
    });

    test('price, bond and roles', () {
      final h = SwapHistoryEntry.fromJson({
        ..._history(roles: ['maker']),
        'escrow_sats': 200000,
      });
      expect(h.priceBtcPerEcx, 0.25);
      expect(h.bondPercent, 0.5);
      expect(h.isMaker, isTrue);
      expect(h.isTaker, isFalse);
      expect(swapShortId('abc:1'), 'abc:1');
    });
  });

  group('CoinShiftLive', () {
    setUp(() {
      if (!GetIt.I.isRegistered<Logger>()) {
        GetIt.I.registerSingleton<Logger>(Logger());
      }
    });

    tearDown(() async => GetIt.I.reset());

    test('writers send positional params with null for an omitted optional', () async {
      final rpc = _RawCoinShift({'txid': 'aa', 'id': 'aa:0'});
      await rpc.createSwapOffer(escrowSats: 100000, btcSats: 50000, minConfs: 3);
      await rpc.cancelSwapOffer('o:0');
      await rpc.modifySwapOffer('o:0', btcSats: 1, reserveUntil: 300);
      await rpc.reserveSwapOffer('o:0', rush: true);
      await rpc.proveSwapPayment('r:0', 'tx', vout: 1);
      await rpc.reclaimSwap('r:0', mode: SwapReclaimMode.reoffer);
      await rpc.reclaimSwap('r:0');
      expect(rpc.calls, [
        [
          'swap_create_offer',
          [100000, 50000, null, null, null, 3, null],
        ],
        [
          'swap_cancel_offer',
          ['o:0', null],
        ],
        [
          'swap_modify_offer',
          ['o:0', 1, null, null, null, 300, null],
        ],
        [
          'swap_reserve',
          ['o:0', null, null, null, true, null],
        ],
        [
          'swap_prove',
          ['r:0', 'tx', 1, null],
        ],
        [
          'swap_reclaim',
          ['r:0', 'reoffer', null, null],
        ],
        [
          'swap_reclaim',
          ['r:0', null, null, null],
        ],
      ]);
    });

    test('readers and the regtest helpers call their methods', () async {
      final rpc = _RawCoinShift(null);
      expect(await rpc.getSwapReservation('r:0'), isNull);
      await rpc.markSwapPaid('r:0', 'tx');
      expect(await rpc.listSwapOffers(), isEmpty);
      final guest = _RawCoinShift({'txid': 'bb', 'sats': 5});
      await guest.payFromBtcGuest('r:0', force: true);
      await guest.sweepToBtcGuest('o:0');
      await guest.getSwapPaymentInstructions('r:0', rush: true);
      expect(rpc.calls, [
        [
          'swap_reservation',
          ['r:0'],
        ],
        [
          'swap_mark_paid',
          ['r:0', 'tx', null],
        ],
        ['swap_offers', []],
      ]);
      expect(guest.calls, [
        [
          'swap_regtest_pay_from_guest',
          ['r:0', true],
        ],
        [
          'swap_regtest_sweep_to_guest',
          ['o:0'],
        ],
        [
          'swap_payment_instructions',
          ['r:0', null, true],
        ],
      ]);
    });

    test('getWalletBalance reads balance with its swap parts', () async {
      final rpc = _RawCoinShift({
        'total_sats': 10,
        'available_sats': 4,
        'locked_in_swaps_sats': 3,
        'bonds_posted_sats': 2,
        'locked_payouts_sats': 1,
      });
      final b = await rpc.getWalletBalance();
      expect(rpc.calls, [
        ['balance', []],
      ]);
      expect(
        [b.totalSats, b.availableSats, b.lockedInSwapsSats, b.bondsPostedSats, b.lockedPayoutsSats],
        [10, 4, 3, 2, 1],
      );
      expect(CoinShiftWalletBalance.fromJson(const {}).availableSats, 0);
    });
  });

  group('MockCoinShiftRPC', () {
    test('offer, reserve, pay and reclaim mutate the lists', () async {
      final rpc = MockCoinShiftRPC();
      final created = await rpc.createSwapOffer(escrowSats: 100000, btcSats: 300);
      expect(rpc.swapOffers, isEmpty, reason: 'the offer is only in the mempool');
      await expectLater(
        rpc.reserveSwapOffer(created.id!),
        throwsA(_says('offer ${created.id} is not in an L2 block yet')),
      );
      rpc.confirmSwapOffer(created.id!);
      final offer = rpc.swapOffers.single;
      expect(offer.id, created.id);
      expect(offer.terms.bondSats, 1000);
      expect(offer.terms.minConfs, 3);
      expect(offer.terms.reserveUntil, 100);
      expect(offer.dustWarning, isTrue);

      await expectLater(rpc.reserveSwapOffer(offer.id), throwsA(_says('offer too new: wait 3 more L2 blocks')));
      await expectLater(rpc.reserveSwapOffer(offer.id, rush: true), throwsA(_says('standard BTC nodes')));
      final reserved = await rpc.reserveSwapOffer(offer.id, rush: true, acceptDust: true);
      expect(rpc.swapOffers, isEmpty);
      expect(rpc.swapReservations, isEmpty, reason: 'the Reserve is only in the mempool');
      expect(await rpc.getSwapReservation(reserved.id!), isNull);
      expect(rpc.swapHistory.single.status, SwapHistoryStatus.pendingL2);
      final pending = await rpc.getSwapPaymentInstructions(reserved.id!, rush: true);
      expect(pending.address, isNull);
      expect(pending.reason, 'the reservation is not in an L2 block yet');

      rpc.confirmSwapReservation(reserved.id!, l2Burials: 1);
      final res = rpc.swapReservations.single;
      expect(res.id, reserved.id);
      expect(res.timeoutAt, res.payDeadline + 1);
      expect(res.isMaker && res.isTaker, isTrue);
      expect(rpc.swapHistory.single.status, SwapHistoryStatus.reserved);
      final young = await rpc.getSwapPaymentInstructions(res.id);
      expect(young.address, isNull);
      expect(young.reason, 'wait 2 more L2 blocks (or use rush)');
      final rushed = await rpc.getSwapPaymentInstructions(res.id, rush: true);
      expect(rushed.address, mockSwapAddress);
      expect(rushed.warning, swapRushWarning);
      rpc.btcGuestTip = 2;
      expect(
        (await rpc.getSwapPaymentInstructions(res.id, rush: true)).reason,
        startsWith('CoinShift is 2 BTC blocks'),
      );
      rpc.btcGuestConnected = false;
      expect((await rpc.getSwapPaymentInstructions(res.id, rush: true)).reason, startsWith('unknown real BTC tip'));
      expect((await rpc.getSwapPaymentInstructions(res.id, realBtcTip: 0, rush: true)).safeToPay, isTrue);
      rpc
        ..btcGuestConnected = true
        ..btcGuestTip = null;

      await rpc.markSwapPaid(res.id, 'tx', vout: 2);
      expect(rpc.swapHistory.single.paid.toString(), 'tx:2');
      final paid = await rpc.getSwapPaymentInstructions(res.id, rush: true);
      expect(paid.paid.toString(), 'tx:2');
      expect(paid.address, isNull, reason: 'a paid reservation never shows the address again');
      expect(paid.reason, 'already paid in tx:2');
      await expectLater(rpc.payFromBtcGuest(res.id), throwsA(_says('not safe to pay')));

      await expectLater(rpc.reclaimSwap(res.id), throwsException, reason: 'not reclaimable yet');
      rpc.swapReservations = [res.copyWith(reclaimable: true)];
      final reclaimed = await rpc.reclaimSwap(res.id, mode: SwapReclaimMode.reoffer);
      expect(rpc.swapHistory.single.status, SwapHistoryStatus.reclaimed);
      expect(rpc.swapOffers, isEmpty, reason: 'the re-offer is only in the mempool');
      rpc.confirmSwapOffer(reclaimed.id!);
      expect(rpc.swapOffers.single.id, reclaimed.id);
      expect(rpc.swapCalls.where((c) => c.$1 == 'swap_reclaim').last.$2, [res.id, 'reoffer', null, null]);
    });

    test('cancel, modify and reserve of a missing offer give the node\'s texts', () async {
      final rpc = MockCoinShiftRPC()..swapOffers = [_mockOffer('aa:0'), _mockOffer('bb:0')];
      final reserve = await rpc.reserveSwapOffer('aa:0', rush: true);
      const gone = 'swap output aa:0 is not in the UTXO set (spent or unknown)';
      await expectLater(
        rpc.cancelSwapOffer('aa:0'),
        throwsA(_says(gone)),
        reason: 'the Reserve is only in the mempool',
      );

      rpc.confirmSwapReservation(reserve.id!);
      final reserved = 'offer aa:0 is reserved by ${reserve.id}: wait for the swap to end';
      await expectLater(rpc.cancelSwapOffer('aa:0'), throwsA(_says(reserved)));
      await expectLater(rpc.modifySwapOffer('aa:0', btcSats: 1), throwsA(_says(reserved)));
      await expectLater(rpc.reserveSwapOffer('aa:0'), throwsA(_says(reserved)));

      rpc.swapReservations = [
        for (final r in rpc.swapReservations) r.copyWith(state: SwapReservationState.finalized),
      ];
      await expectLater(rpc.cancelSwapOffer('aa:0'), throwsA(_says(gone)), reason: 'the swap is final');

      final modified = await rpc.modifySwapOffer('bb:0', btcSats: 1);
      final pending = 'offer ${modified.id} is not in an L2 block yet';
      await expectLater(rpc.cancelSwapOffer(modified.id!), throwsA(_says(pending)));
      await expectLater(rpc.modifySwapOffer(modified.id!), throwsA(_says(pending)));
      rpc.confirmSwapOffer(modified.id!, l2Burials: 3);
      expect(rpc.swapOffers.single.terms.btcSats, 1);
      expect(rpc.swapOffers.single.l2Burials, 3);
      await rpc.cancelSwapOffer(modified.id!);
      expect(rpc.swapOffers, isEmpty);
      await expectLater(
        rpc.cancelSwapOffer('cc:1'),
        throwsA(_says('swap output cc:1 is not in the UTXO set (spent or unknown)')),
      );
    });

    test('refusals name outputs as the node does', () async {
      final theirs = SwapOffer(
        id: 'dd:0',
        maker: mockSwapMaker,
        escrowSats: 100000,
        terms: mockSwapTerms(),
        l2Burials: 3,
        addressInUse: true,
      );
      final rpc = MockCoinShiftRPC()
        ..swapOffers = [theirs]
        ..swapReservations = [
          mockSwapReservation('t:0'),
          mockSwapReservation('m:0', roles: {SwapRole.maker}),
        ];
      await expectLater(rpc.cancelSwapOffer('dd:0'), throwsA(_says('not our offer: dd:0')));
      await expectLater(rpc.modifySwapOffer('dd:0', btcSats: 1), throwsA(_says('not our offer: dd:0')));
      await expectLater(
        rpc.reserveSwapOffer('dd:0'),
        throwsA(_says('the payment address is already used by reservation t:0')),
      );
      await expectLater(rpc.reclaimSwap('t:0'), throwsA(_says('not the maker of t:0')));
      await expectLater(rpc.reclaimSwap('m:0'), throwsA(_says('timeout not reached: BTC tip 0, timeout at 121')));
      await expectLater(rpc.getSwapPaymentInstructions('zz:9'), throwsA(_says('unknown reservation zz:9')));
    });

    test('a reclaim marks the reservation\'s BTC payment reclaimed', () async {
      final rpc = MockCoinShiftRPC()
        ..swapReservations = [
          mockSwapReservation(
            'r:0',
            roles: {SwapRole.maker},
            state: SwapReservationState.notProven,
            proven: false,
            reclaimable: true,
          ),
        ]
        ..swapBtcBalance = SwapBtcBalance(
          network: 'regtest',
          offers: [
            SwapBtcOfferBalance(
              accountIndex: 0,
              accountKey: _pubkey,
              payments: const [
                SwapBtcPayment(id: 'r:0', btcTxid: 'aa', vout: 0, sats: 50000, state: SwapBtcPaymentState.notProven),
                SwapBtcPayment(id: 'x:0', btcTxid: 'bb', vout: 0, sats: 9, state: SwapBtcPaymentState.received),
              ],
            ),
          ],
        );
      await rpc.reclaimSwap('r:0');
      final payments = (await rpc.getSwapBtcBalance()).offers.single.payments;
      expect([for (final p in payments) p.state], [SwapBtcPaymentState.reclaimed, SwapBtcPaymentState.received]);
      expect(payments.first.sats, 50000);
    });

    test('scripted polls advance and then hold the last step', () async {
      final rpc = MockCoinShiftRPC()
        ..historyPolls = [
          [mockSwapHistoryEntry('r:0', status: SwapHistoryStatus.proven, confirmations: 1)],
          [mockSwapHistoryEntry('r:0', status: SwapHistoryStatus.proven, confirmations: 2)],
          [mockSwapHistoryEntry('r:0', status: SwapHistoryStatus.finalized)],
        ]
        ..instructionPolls['r:0'] = [
          mockSwapPaymentInstructions('r:0'),
          mockSwapPaymentInstructions('r:0', safeToPay: false, reason: 'too late'),
        ];
      final states = [for (var i = 0; i < 4; i++) (await rpc.listSwapHistory()).single.displayState];
      expect(states, ['Proven (1 of 3 confirmations)', 'Proven (2 of 3 confirmations)', 'Final', 'Final']);
      expect((await rpc.getSwapPaymentInstructions('r:0')).address, mockSwapAddress);
      final hidden = await rpc.getSwapPaymentInstructions('r:0');
      expect(hidden.address, isNull);
      expect(hidden.reason, 'too late');
    });

    test('scripted reservation polls: a new proof, and final stays final', () async {
      final rpc = MockCoinShiftRPC()
        ..reservationPolls = [
          [mockSwapReservation('r:0', state: SwapReservationState.proven, confirmations: 1)],
          [mockSwapReservation('r:0', state: SwapReservationState.notProven, proven: false)],
          [mockSwapReservation('r:0', state: SwapReservationState.proven, confirmations: 1)],
          [mockSwapReservation('r:0', state: SwapReservationState.finalized, confirmations: 3)],
          [mockSwapReservation('r:0', state: SwapReservationState.finalized, proven: false)],
        ];
      final states = [for (var i = 0; i < 6; i++) (await rpc.listSwapReservations()).single.displayState];
      expect(states, [
        'Proven (1 of 3 confirmations)',
        'Not proven',
        'Proven (1 of 3 confirmations)',
        'Final',
        'Final',
        'Final',
      ]);
      expect(rpc.swapReservations.single.proof!.proven, isFalse);
    });

    test('paying a scripted reservation hides its address', () async {
      final rpc = MockCoinShiftRPC()..paymentInstructions['r:0'] = mockSwapPaymentInstructions('r:0');
      expect((await rpc.getSwapPaymentInstructions('r:0')).address, mockSwapAddress);
      await rpc.payFromBtcGuest('r:0');
      final after = await rpc.getSwapPaymentInstructions('r:0');
      expect(after.address, isNull);
      expect(after.safeToPay, isFalse);
      expect(after.reason, 'already paid in mock_btc_txid_pay_from_guest:0');
    });

    test('a scripted error, the regtest helpers and the fixed export', () async {
      final rpc = MockCoinShiftRPC()..paymentInstructions['r:0'] = mockSwapPaymentInstructions('r:0');
      rpc.swapErrors['swap_prove'] = Exception('BlockUnknown');
      await expectLater(rpc.proveSwapPayment('r:0', 'tx'), throwsException);
      expect((await rpc.payFromBtcGuest('r:0')).sats, 50000);
      expect((await rpc.sweepToBtcGuest('o:0')).txid, 'mock_btc_txid_sweep_to_guest');
      expect((await rpc.exportSwapOfferDescriptor('o:0')).rangeEnd, 1);
      expect(rpc.swapCalls.map((c) => c.$1), containsAllInOrder(['swap_prove', 'swap_regtest_pay_from_guest']));
    });
  });
}
