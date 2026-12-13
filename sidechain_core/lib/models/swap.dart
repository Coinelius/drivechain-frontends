// CoinShift ECX-for-BTC swap results; parsing never throws on unknown or missing fields.

int _int(Object? v) => v is num ? v.toInt() : 0;
int? _intOrNull(Object? v) => v is num ? v.toInt() : null;
String _str(Object? v) => v is String ? v : '';
String? _strOrNull(Object? v) => v is String ? v : null;
bool _bool(Object? v) => v is bool && v;
Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};
List<dynamic> _list(Object? v) => v is List ? v : const [];
T _enum<T extends Enum>(List<T> values, Object? v, T unknown) =>
    values.firstWhere((e) => _wireName(e.name) == v, orElse: () => unknown);

// camelCase enum name to the node's snake_case.
String _wireName(String name) => name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

/// `<txid>:<vout>` shortened to the first 8 hex digits of the txid.
String swapShortId(String id) {
  final colon = id.lastIndexOf(':');
  final txid = colon < 0 ? id : id.substring(0, colon);
  final vout = colon < 0 ? '' : id.substring(colon);
  return txid.length <= 8 ? id : '${txid.substring(0, 8)}…$vout';
}

/// The node's warning for a rush reservation.
const swapRushWarning =
    'Rush skips the 3-block safety waits. If the CoinShift chain reorganizes, a rival reservation can take this '
    'offer, and your BTC payment can then go to the maker or prove the rival\'s reservation. Use rush only for small '
    'amounts.';

String _provenLabel(int confirmations, int minConfs) => 'Proven ($confirmations of $minConfs confirmations)';

enum SwapRole { maker, taker }

Set<SwapRole> _roles(Object? v) => {
  for (final r in _list(v))
    for (final role in SwapRole.values)
      if (role.name == r) role,
};

/// A BIP32 account public key of an offer.
class SwapAccountKey {
  final String pubkey;
  final String chainCode;

  const SwapAccountKey({required this.pubkey, required this.chainCode});

  factory SwapAccountKey.fromJson(Map<String, dynamic> json) =>
      SwapAccountKey(pubkey: _str(json['pubkey']), chainCode: _str(json['chain_code']));
}

/// The terms an offer sets; copied into its reservations.
class SwapTerms {
  final SwapAccountKey account;
  final int btcSats;
  final int bondSats;
  final int window;
  final int minConfs;
  final int reserveUntil;

  const SwapTerms({
    required this.account,
    required this.btcSats,
    required this.bondSats,
    required this.window,
    required this.minConfs,
    required this.reserveUntil,
  });

  factory SwapTerms.fromJson(Map<String, dynamic> json) => SwapTerms(
    account: SwapAccountKey.fromJson(_map(json['account'])),
    btcSats: _int(json['btc_sats']),
    bondSats: _int(json['bond_sats']),
    window: _int(json['window']),
    minConfs: _int(json['min_confs']),
    reserveUntil: _int(json['reserve_until']),
  );

  /// BTC paid per ECX of [escrowSats].
  double priceBtcPerEcx(int escrowSats) => escrowSats == 0 ? 0 : btcSats / escrowSats;

  /// The bond as a percent of [escrowSats].
  double bondPercent(int escrowSats) => escrowSats == 0 ? 0 : bondSats * 100 / escrowSats;
}

enum SwapOfferState { offered, expired, unknown }

/// An unreserved offer.
class SwapOffer {
  final String id;
  final String maker;
  final int escrowSats;
  final SwapTerms terms;
  final int nextChild;
  final bool mine;
  final SwapOfferState state;
  final int l2Burials;
  final bool dustWarning;

  /// The next payment address is already reserved.
  final bool addressInUse;

  const SwapOffer({
    required this.id,
    required this.maker,
    required this.escrowSats,
    required this.terms,
    this.nextChild = 0,
    this.mine = false,
    this.state = SwapOfferState.offered,
    this.l2Burials = 0,
    this.dustWarning = false,
    this.addressInUse = false,
  });

  factory SwapOffer.fromJson(Map<String, dynamic> json) => SwapOffer(
    id: _str(json['id']),
    maker: _str(json['maker']),
    escrowSats: _int(json['escrow_sats']),
    terms: SwapTerms.fromJson(_map(json['terms'])),
    nextChild: _int(json['next_child']),
    mine: _bool(json['mine']),
    state: _enum(SwapOfferState.values, json['state'], SwapOfferState.unknown),
    l2Burials: _int(json['l2_burials']),
    dustWarning: _bool(json['dust_warning']),
    addressInUse: _bool(json['address_in_use']),
  );

  SwapOffer copyWith({int? l2Burials}) => SwapOffer(
    id: id,
    maker: maker,
    escrowSats: escrowSats,
    terms: terms,
    nextChild: nextChild,
    mine: mine,
    state: state,
    l2Burials: l2Burials ?? this.l2Burials,
    dustWarning: dustWarning,
    addressInUse: addressInUse,
  );

  String get shortId => swapShortId(id);
  double get priceBtcPerEcx => terms.priceBtcPerEcx(escrowSats);
  double get bondPercent => terms.bondPercent(escrowSats);
  bool get isMaker => mine;

  String get displayState => switch (state) {
    SwapOfferState.offered => 'Offered',
    SwapOfferState.expired => 'Expired',
    SwapOfferState.unknown => 'Unknown',
  };
}

/// The proof of a reservation.
class SwapProofInfo {
  final String btcBlock;
  final int btcHeight;
  final String btcTxid;
  final int vout;
  final int paidBtcSats;
  final bool late;

  /// The block is on the BTC best chain now.
  final bool proven;

  /// 0 when not proven.
  final int confirmations;
  final int minConfs;
  final bool isFinal;

  /// The L2 height that made it final.
  final int? finalL2;
  final int amountSats;
  final int proveFeeLeftSats;

  const SwapProofInfo({
    required this.btcBlock,
    required this.btcHeight,
    required this.btcTxid,
    required this.vout,
    required this.paidBtcSats,
    this.late = false,
    this.proven = true,
    this.confirmations = 0,
    required this.minConfs,
    this.isFinal = false,
    this.finalL2,
    required this.amountSats,
    this.proveFeeLeftSats = 0,
  });

  factory SwapProofInfo.fromJson(Map<String, dynamic> json) => SwapProofInfo(
    btcBlock: _str(json['btc_block']),
    btcHeight: _int(json['btc_height']),
    btcTxid: _str(json['btc_txid']),
    vout: _int(json['vout']),
    paidBtcSats: _int(json['paid_btc_sats']),
    late: _bool(json['late']),
    proven: _bool(json['proven']),
    confirmations: _int(json['confirmations']),
    minConfs: _int(json['min_confs']),
    isFinal: _bool(json['final']),
    finalL2: _intOrNull(json['final_l2']),
    amountSats: _int(json['amount_sats']),
    proveFeeLeftSats: _int(json['prove_fee_left_sats']),
  );
}

enum SwapReservationState { reserved, proven, notProven, finalized, unknown }

SwapReservationState _reservationState(Object? v) =>
    v == 'final' ? SwapReservationState.finalized : _enum(SwapReservationState.values, v, SwapReservationState.unknown);

/// A reservation in state, from `swap_reservations`.
class SwapReservation {
  final String id;
  final String offerAccount;
  final String maker;
  final String payout;
  final int escrowSats;
  final SwapTerms terms;
  final int child;
  final int reservedTip;
  final int payDeadline;

  /// `pay_deadline + 1`: the maker may reclaim from this BTC height.
  final int timeoutAt;
  final int maxProveFeeSats;
  final SwapReservationState state;
  final SwapProofInfo? proof;
  final bool reclaimable;

  /// Watch-only payment address, only when we are the maker.
  final String? watchAddress;
  final int btcTipL2;
  final int? btcTipGuest;
  final int l2Burials;
  final Set<SwapRole> roles;

  const SwapReservation({
    required this.id,
    this.offerAccount = '',
    required this.maker,
    required this.payout,
    required this.escrowSats,
    required this.terms,
    this.child = 0,
    required this.reservedTip,
    required this.payDeadline,
    required this.timeoutAt,
    this.maxProveFeeSats = 0,
    required this.state,
    this.proof,
    this.reclaimable = false,
    this.watchAddress,
    this.btcTipL2 = 0,
    this.btcTipGuest,
    this.l2Burials = 0,
    this.roles = const {},
  });

  factory SwapReservation.fromJson(Map<String, dynamic> json) => SwapReservation(
    id: _str(json['id']),
    offerAccount: _str(json['offer_account']),
    maker: _str(json['maker']),
    payout: _str(json['payout']),
    escrowSats: _int(json['escrow_sats']),
    terms: SwapTerms.fromJson(_map(json['terms'])),
    child: _int(json['child']),
    reservedTip: _int(json['reserved_tip']),
    payDeadline: _int(json['pay_deadline']),
    timeoutAt: _int(json['timeout_at']),
    maxProveFeeSats: _int(json['max_prove_fee_sats']),
    state: _reservationState(json['state']),
    proof: json['proof'] is Map<String, dynamic> ? SwapProofInfo.fromJson(json['proof'] as Map<String, dynamic>) : null,
    reclaimable: _bool(json['reclaimable']),
    watchAddress: _strOrNull(json['watch_address']),
    btcTipL2: _int(json['btc_tip_l2']),
    btcTipGuest: _intOrNull(json['btc_tip_guest']),
    l2Burials: _int(json['l2_burials']),
    roles: _roles(json['roles']),
  );

  SwapReservation copyWith({SwapReservationState? state, SwapProofInfo? proof, bool? reclaimable, int? l2Burials}) =>
      SwapReservation(
        id: id,
        offerAccount: offerAccount,
        maker: maker,
        payout: payout,
        escrowSats: escrowSats,
        terms: terms,
        child: child,
        reservedTip: reservedTip,
        payDeadline: payDeadline,
        timeoutAt: timeoutAt,
        maxProveFeeSats: maxProveFeeSats,
        state: state ?? this.state,
        proof: proof ?? this.proof,
        reclaimable: reclaimable ?? this.reclaimable,
        watchAddress: watchAddress,
        btcTipL2: btcTipL2,
        btcTipGuest: btcTipGuest,
        l2Burials: l2Burials ?? this.l2Burials,
        roles: roles,
      );

  String get shortId => swapShortId(id);
  double get priceBtcPerEcx => terms.priceBtcPerEcx(escrowSats);
  double get bondPercent => terms.bondPercent(escrowSats);
  bool get isMaker => roles.contains(SwapRole.maker);
  bool get isTaker => roles.contains(SwapRole.taker);
  bool get late => proof?.late ?? false;

  String get displayState => switch (state) {
    SwapReservationState.reserved => 'Reserved',
    SwapReservationState.proven => _provenLabel(proof?.confirmations ?? 0, proof?.minConfs ?? terms.minConfs),
    SwapReservationState.notProven => 'Not proven',
    SwapReservationState.finalized => 'Final',
    SwapReservationState.unknown => 'Unknown',
  };
}

/// A BTC output: `{txid, vout}`.
class SwapBtcOutPoint {
  final String txid;
  final int vout;

  const SwapBtcOutPoint({required this.txid, required this.vout});

  static SwapBtcOutPoint? fromJson(Object? json) =>
      json is Map<String, dynamic> ? SwapBtcOutPoint(txid: _str(json['txid']), vout: _int(json['vout'])) : null;

  @override
  String toString() => '$txid:$vout';
}

/// Where and how much the taker pays, and whether it is safe now.
class SwapPaymentInstructions {
  final String id;
  final bool safeToPay;

  /// The first failing check when not safe.
  final String? reason;
  final bool rush;
  final String? warning;

  /// Only when safe to pay.
  final String? address;
  final int btcSats;
  final int payDeadline;
  final int timeoutAt;
  final int btcTipL2;
  final int? btcTipGuest;
  final int blocksLeft;
  final int minConfs;
  final int l2Burials;
  final int l2BurialsNeeded;
  final SwapBtcOutPoint? paid;

  const SwapPaymentInstructions({
    required this.id,
    required this.safeToPay,
    this.reason,
    this.rush = false,
    this.warning,
    this.address,
    required this.btcSats,
    required this.payDeadline,
    required this.timeoutAt,
    this.btcTipL2 = 0,
    this.btcTipGuest,
    this.blocksLeft = 0,
    this.minConfs = 0,
    this.l2Burials = 0,
    this.l2BurialsNeeded = 0,
    this.paid,
  });

  factory SwapPaymentInstructions.fromJson(Map<String, dynamic> json) => SwapPaymentInstructions(
    id: _str(json['id']),
    safeToPay: _bool(json['safe_to_pay']),
    reason: _strOrNull(json['reason']),
    rush: _bool(json['rush']),
    warning: _strOrNull(json['warning']),
    address: _strOrNull(json['address']),
    btcSats: _int(json['btc_sats']),
    payDeadline: _int(json['pay_deadline']),
    timeoutAt: _int(json['timeout_at']),
    btcTipL2: _int(json['btc_tip_l2']),
    btcTipGuest: _intOrNull(json['btc_tip_guest']),
    blocksLeft: _int(json['blocks_left']),
    minConfs: _int(json['min_confs']),
    l2Burials: _int(json['l2_burials']),
    l2BurialsNeeded: _int(json['l2_burials_needed']),
    paid: SwapBtcOutPoint.fromJson(json['paid']),
  );
}

enum SwapHistoryStatus { pendingL2, reserved, proving, proven, notProven, finalized, paidOut, reclaimed, gone, unknown }

SwapHistoryStatus _historyStatus(Object? v) =>
    v == 'final' ? SwapHistoryStatus.finalized : _enum(SwapHistoryStatus.values, v, SwapHistoryStatus.unknown);

/// One reservation this wallet has seen, from `swap_history`.
class SwapHistoryEntry {
  final String id;
  final Set<SwapRole> roles;
  final int escrowSats;
  final SwapTerms terms;
  final int child;
  final int reservedTip;
  final int payDeadline;
  final int timeoutAt;
  final SwapHistoryStatus status;
  final int? confirmations;
  final int minConfs;
  final bool late;
  final int? finalL2;
  final SwapBtcOutPoint? paid;

  /// The payee's spend or the Reclaim.
  final String? outcomeTxid;
  final String? watchAddress;

  const SwapHistoryEntry({
    required this.id,
    this.roles = const {},
    required this.escrowSats,
    required this.terms,
    this.child = 0,
    required this.reservedTip,
    required this.payDeadline,
    required this.timeoutAt,
    required this.status,
    this.confirmations,
    required this.minConfs,
    this.late = false,
    this.finalL2,
    this.paid,
    this.outcomeTxid,
    this.watchAddress,
  });

  factory SwapHistoryEntry.fromJson(Map<String, dynamic> json) => SwapHistoryEntry(
    id: _str(json['id']),
    roles: _roles(json['roles']),
    escrowSats: _int(json['escrow_sats']),
    terms: SwapTerms.fromJson(_map(json['terms'])),
    child: _int(json['child']),
    reservedTip: _int(json['reserved_tip']),
    payDeadline: _int(json['pay_deadline']),
    timeoutAt: _int(json['timeout_at']),
    status: _historyStatus(json['status']),
    confirmations: _intOrNull(json['confirmations']),
    minConfs: _int(json['min_confs']),
    late: _bool(json['late']),
    finalL2: _intOrNull(json['final_l2']),
    paid: SwapBtcOutPoint.fromJson(json['paid']),
    outcomeTxid: _strOrNull(json['outcome_txid']),
    watchAddress: _strOrNull(json['watch_address']),
  );

  SwapHistoryEntry copyWith({
    SwapHistoryStatus? status,
    int? confirmations,
    SwapBtcOutPoint? paid,
    String? outcomeTxid,
  }) => SwapHistoryEntry(
    id: id,
    roles: roles,
    escrowSats: escrowSats,
    terms: terms,
    child: child,
    reservedTip: reservedTip,
    payDeadline: payDeadline,
    timeoutAt: timeoutAt,
    status: status ?? this.status,
    confirmations: confirmations ?? this.confirmations,
    minConfs: minConfs,
    late: late,
    finalL2: finalL2,
    paid: paid ?? this.paid,
    outcomeTxid: outcomeTxid ?? this.outcomeTxid,
    watchAddress: watchAddress,
  );

  String get shortId => swapShortId(id);
  double get priceBtcPerEcx => terms.priceBtcPerEcx(escrowSats);
  double get bondPercent => terms.bondPercent(escrowSats);
  bool get isMaker => roles.contains(SwapRole.maker);
  bool get isTaker => roles.contains(SwapRole.taker);

  String get displayState => switch (status) {
    SwapHistoryStatus.pendingL2 => 'Reserving',
    SwapHistoryStatus.reserved => 'Reserved',
    SwapHistoryStatus.proving => 'Proving',
    SwapHistoryStatus.proven => _provenLabel(confirmations ?? 0, minConfs),
    SwapHistoryStatus.notProven => 'Not proven',
    SwapHistoryStatus.finalized => 'Final',
    SwapHistoryStatus.paidOut => 'Paid out',
    SwapHistoryStatus.reclaimed => 'Reclaimed',
    SwapHistoryStatus.gone => 'Gone',
    SwapHistoryStatus.unknown => 'Unknown',
  };
}

enum SwapBtcPaymentState { received, pending, notProven, reclaimed, unknown }

/// One BTC payment to one of our offers.
class SwapBtcPayment {
  final String id;
  final String btcTxid;
  final int vout;
  final int sats;
  final String btcBlock;
  final int confirmations;
  final int minConfs;

  /// `received` means final.
  final SwapBtcPaymentState state;

  const SwapBtcPayment({
    required this.id,
    required this.btcTxid,
    required this.vout,
    required this.sats,
    this.btcBlock = '',
    this.confirmations = 0,
    this.minConfs = 0,
    required this.state,
  });

  factory SwapBtcPayment.fromJson(Map<String, dynamic> json) => SwapBtcPayment(
    id: _str(json['id']),
    btcTxid: _str(json['btc_txid']),
    vout: _int(json['vout']),
    sats: _int(json['sats']),
    btcBlock: _str(json['btc_block']),
    confirmations: _int(json['confirmations']),
    minConfs: _int(json['min_confs']),
    state: _enum(SwapBtcPaymentState.values, json['state'], SwapBtcPaymentState.unknown),
  );

  SwapBtcPayment copyWith({SwapBtcPaymentState? state}) => SwapBtcPayment(
    id: id,
    btcTxid: btcTxid,
    vout: vout,
    sats: sats,
    btcBlock: btcBlock,
    confirmations: confirmations,
    minConfs: minConfs,
    state: state ?? this.state,
  );
}

/// The BTC one offer account has received.
class SwapBtcOfferBalance {
  final int accountIndex;
  final String accountKey;
  final List<String> offerIds;
  final int receivedSats;
  final int pendingSats;
  final bool exported;
  final List<SwapBtcPayment> payments;

  const SwapBtcOfferBalance({
    required this.accountIndex,
    required this.accountKey,
    this.offerIds = const [],
    this.receivedSats = 0,
    this.pendingSats = 0,
    this.exported = false,
    this.payments = const [],
  });

  factory SwapBtcOfferBalance.fromJson(Map<String, dynamic> json) => SwapBtcOfferBalance(
    accountIndex: _int(json['account_index']),
    accountKey: _str(json['account_key']),
    offerIds: [for (final id in _list(json['offer_ids'])) _str(id)],
    receivedSats: _int(json['received_sats']),
    pendingSats: _int(json['pending_sats']),
    exported: _bool(json['exported']),
    payments: [for (final p in _list(json['payments'])) SwapBtcPayment.fromJson(_map(p))],
  );
}

/// BTC received by our offers.
class SwapBtcBalance {
  final String network;
  final int receivedSats;
  final int pendingSats;
  final List<SwapBtcOfferBalance> offers;

  const SwapBtcBalance({this.network = '', this.receivedSats = 0, this.pendingSats = 0, this.offers = const []});

  factory SwapBtcBalance.fromJson(Map<String, dynamic> json) => SwapBtcBalance(
    network: _str(json['network']),
    receivedSats: _int(json['received_sats']),
    pendingSats: _int(json['pending_sats']),
    offers: [for (final o in _list(json['offers'])) SwapBtcOfferBalance.fromJson(_map(o))],
  );
}

/// One payment address of an exported offer account.
class SwapExportAddress {
  final int child;
  final String address;
  final String? id;
  final int? paidSats;

  const SwapExportAddress({required this.child, required this.address, this.id, this.paidSats});

  factory SwapExportAddress.fromJson(Map<String, dynamic> json) => SwapExportAddress(
    child: _int(json['child']),
    address: _str(json['address']),
    id: _strOrNull(json['id']),
    paidSats: _intOrNull(json['paid_sats']),
  );
}

/// The descriptor of one offer account; it holds a private key.
class SwapDescriptorExport {
  final int accountIndex;
  final String descriptor;
  final int rangeStart;
  final int rangeEnd;
  final int timestamp;
  final String network;
  final List<SwapExportAddress> addresses;

  /// JSON for Core's `importdescriptors`.
  final String coreImport;
  final String warning;

  const SwapDescriptorExport({
    required this.accountIndex,
    required this.descriptor,
    required this.rangeStart,
    required this.rangeEnd,
    required this.timestamp,
    required this.network,
    this.addresses = const [],
    required this.coreImport,
    this.warning = '',
  });

  factory SwapDescriptorExport.fromJson(Map<String, dynamic> json) {
    final range = _list(json['range']);
    return SwapDescriptorExport(
      accountIndex: _int(json['account_index']),
      descriptor: _str(json['descriptor']),
      rangeStart: range.isNotEmpty ? _int(range[0]) : 0,
      rangeEnd: range.length > 1 ? _int(range[1]) : 0,
      timestamp: _int(json['timestamp']),
      network: _str(json['network']),
      addresses: [for (final a in _list(json['addresses'])) SwapExportAddress.fromJson(_map(a))],
      coreImport: _str(json['core_import']),
      warning: _str(json['warning']),
    );
  }
}

/// The swap parameters of the node's network.
class SwapParams {
  final String network;
  final String hrp;
  final int minConfsMin;
  final int minConfsMax;
  final int defaultMinConfs;
  final int windowMin;
  final int windowMax;
  final int defaultWindow;
  final int minPayWindow;
  final int reserveSlack;
  final int maxProveFeeCapSats;
  final int maxProofBytes;
  final int maxTipLag;
  final int l2Burials;
  final int defaultLifetime;
  final int dustSats;
  final int payMargin;

  const SwapParams({
    required this.network,
    required this.hrp,
    required this.minConfsMin,
    required this.minConfsMax,
    required this.defaultMinConfs,
    required this.windowMin,
    required this.windowMax,
    required this.defaultWindow,
    required this.minPayWindow,
    required this.reserveSlack,
    required this.maxProveFeeCapSats,
    required this.maxProofBytes,
    required this.maxTipLag,
    required this.l2Burials,
    required this.defaultLifetime,
    required this.dustSats,
    required this.payMargin,
  });

  /// The regtest values.
  static const regtest = SwapParams(
    network: 'regtest',
    hrp: 'bcrt',
    minConfsMin: 1,
    minConfsMax: 10,
    defaultMinConfs: 3,
    windowMin: 2,
    windowMax: 20,
    defaultWindow: 10,
    minPayWindow: 1,
    reserveSlack: 6,
    maxProveFeeCapSats: 10000,
    maxProofBytes: 65536,
    maxTipLag: 1,
    l2Burials: 3,
    defaultLifetime: 100,
    dustSats: 330,
    payMargin: 2,
  );

  factory SwapParams.fromJson(Map<String, dynamic> json) {
    final minConfs = _list(json['min_confs']);
    final window = _list(json['window']);
    return SwapParams(
      network: _str(json['network']),
      hrp: _str(json['hrp']),
      minConfsMin: minConfs.isNotEmpty ? _int(minConfs[0]) : 0,
      minConfsMax: minConfs.length > 1 ? _int(minConfs[1]) : 0,
      defaultMinConfs: _int(json['default_min_confs']),
      windowMin: window.isNotEmpty ? _int(window[0]) : 0,
      windowMax: window.length > 1 ? _int(window[1]) : 0,
      defaultWindow: _int(json['default_window']),
      minPayWindow: _int(json['min_pay_window']),
      reserveSlack: _int(json['reserve_slack']),
      maxProveFeeCapSats: _int(json['max_prove_fee_cap_sats']),
      maxProofBytes: _int(json['max_proof_bytes']),
      maxTipLag: _int(json['max_tip_lag']),
      l2Burials: _int(json['l2_burials']),
      defaultLifetime: _int(json['default_lifetime']),
      dustSats: _int(json['dust_sats']),
      payMargin: _int(json['pay_margin']),
    );
  }

  bool get isRegtest => network == 'regtest';
}

/// The tx a swap writer sent, and the new offer or reservation id.
class SwapTxResult {
  final String txid;
  final String? id;

  const SwapTxResult({required this.txid, this.id});

  factory SwapTxResult.fromJson(Map<String, dynamic> json) =>
      SwapTxResult(txid: _str(json['txid']), id: _strOrNull(json['id']));
}

/// A BTC tx the guest wallet sent.
class SwapGuestTxResult {
  final String txid;
  final int sats;

  const SwapGuestTxResult({required this.txid, required this.sats});

  factory SwapGuestTxResult.fromJson(Map<String, dynamic> json) =>
      SwapGuestTxResult(txid: _str(json['txid']), sats: _int(json['sats']));
}

/// The CoinShift wallet balance, from `balance`.
class CoinShiftWalletBalance {
  final int totalSats;
  final int availableSats;

  /// Escrow of our live offers and of our reservations.
  final int lockedInSwapsSats;

  /// Bond of every reservation whose payout is ours.
  final int bondsPostedSats;

  /// Our payouts that are not final.
  final int lockedPayoutsSats;

  const CoinShiftWalletBalance({
    this.totalSats = 0,
    this.availableSats = 0,
    this.lockedInSwapsSats = 0,
    this.bondsPostedSats = 0,
    this.lockedPayoutsSats = 0,
  });

  factory CoinShiftWalletBalance.fromJson(Map<String, dynamic> json) => CoinShiftWalletBalance(
    totalSats: _int(json['total_sats']),
    availableSats: _int(json['available_sats']),
    lockedInSwapsSats: _int(json['locked_in_swaps_sats']),
    bondsPostedSats: _int(json['bonds_posted_sats']),
    lockedPayoutsSats: _int(json['locked_payouts_sats']),
  );
}

/// What `swap_reclaim` does with the covenant.
enum SwapReclaimMode { withdraw, reoffer }
