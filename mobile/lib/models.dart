// Data models mirroring the ClearKarat API. Weights are grams (double).
// PHP may send whole numbers as ints, so every number goes through _d().

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
int? _i(dynamic v) => v == null ? null : (v as num).toInt();

class Person {
  final int id;
  final String name;
  final String? nameLocal;
  final String role;
  final String? businessName;
  final String phone;

  Person({required this.id, required this.name, this.nameLocal, required this.role, this.businessName, required this.phone});

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        id: j['id'] as int,
        name: j['name'] as String,
        nameLocal: j['name_local'] as String?,
        role: j['role'] as String,
        businessName: j['business_name'] as String?,
        phone: (j['phone'] ?? '') as String,
      );

  String get display => businessName ?? name;
  bool get isJeweller => role == 'jeweller';
}

class Me extends Person {
  final String language;
  Me({required super.id, required super.name, super.nameLocal, required super.role, super.businessName, required super.phone, required this.language});

  factory Me.fromJson(Map<String, dynamic> j) {
    final p = Person.fromJson(j);
    return Me(id: p.id, name: p.name, nameLocal: p.nameLocal, role: p.role, businessName: p.businessName, phone: p.phone, language: (j['language'] ?? 'en') as String);
  }
}

class Partner {
  final Person person;
  final double balanceG;
  final double defaultWastagePercent;
  final int openJobs;
  final int pendingEntries;

  Partner({required this.person, required this.balanceG, required this.defaultWastagePercent, required this.openJobs, required this.pendingEntries});

  factory Partner.fromJson(Map<String, dynamic> j) => Partner(
        person: Person.fromJson(j),
        balanceG: _d(j['balance_g']),
        defaultWastagePercent: _d(j['default_wastage_percent']),
        openJobs: (j['open_jobs'] ?? 0) as int,
        pendingEntries: (j['pending_entries'] ?? 0) as int,
      );
}

class JobRef {
  final int id;
  final String code;
  final String item;
  final String customer;
  final double agreedWastagePercent;
  final String? dueDate;

  JobRef({required this.id, required this.code, required this.item, required this.customer, required this.agreedWastagePercent, this.dueDate});

  factory JobRef.fromJson(Map<String, dynamic> j) => JobRef(
        id: j['id'] as int,
        code: j['code'] as String,
        item: j['item_description'] as String,
        customer: (j['customer_name'] ?? '') as String,
        agreedWastagePercent: _d(j['agreed_wastage_percent']),
        dueDate: j['due_date'] as String?,
      );
}

class Amendment {
  final int id;
  final String requestedBy;
  final String reason;
  final Map<String, dynamic> proposed;
  final bool canRespond;

  Amendment({required this.id, required this.requestedBy, required this.reason, required this.proposed, required this.canRespond});

  factory Amendment.fromJson(Map<String, dynamic> j) => Amendment(
        id: j['id'] as int,
        requestedBy: ((j['requested_by'] ?? {})['name'] ?? '') as String,
        reason: (j['reason'] ?? '') as String,
        proposed: Map<String, dynamic>.from((j['proposed'] ?? {}) as Map),
        canRespond: (j['can_respond'] ?? false) as bool,
      );
}

class Tx {
  final int id;
  final String code;
  final String type; // issue | return | reversal
  final String status; // draft | pending | approved | rejected
  final Person jeweller;
  final Person karigar;
  final JobRef? job;
  final double grossG;
  final int fineness;
  final String purityLabel;
  final double fineG;
  final double wastageG;
  final double allowedWastageG;
  final bool wastageExceeds;
  final double balanceEffectG;
  final String? notes;
  final int createdBy;
  final String? approvedAt;
  final String? rejectedReason;
  final int? sequence;
  final String? entryHash;
  final String qrPayload;
  final int? supersededById;
  final Amendment? pendingAmendment;
  final Map<String, bool> can;
  final String createdAt;

  Tx({
    required this.id, required this.code, required this.type, required this.status, required this.jeweller,
    required this.karigar, this.job, required this.grossG, required this.fineness, required this.purityLabel,
    required this.fineG, required this.wastageG, required this.allowedWastageG, required this.wastageExceeds,
    required this.balanceEffectG, this.notes, required this.createdBy, this.approvedAt, this.rejectedReason,
    this.sequence, this.entryHash, required this.qrPayload, this.supersededById, this.pendingAmendment,
    required this.can, required this.createdAt,
  });

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['id'] as int,
        code: j['code'] as String,
        type: j['type'] as String,
        status: j['status'] as String,
        jeweller: Person.fromJson(Map<String, dynamic>.from(j['jeweller'] as Map)),
        karigar: Person.fromJson(Map<String, dynamic>.from(j['karigar'] as Map)),
        job: j['job'] == null ? null : JobRef.fromJson(Map<String, dynamic>.from(j['job'] as Map)),
        grossG: _d(j['gross_weight_g']),
        fineness: (j['purity_fineness'] as num).toInt(),
        purityLabel: (j['purity_label'] ?? '') as String,
        fineG: _d(j['fine_weight_g']),
        wastageG: _d(j['wastage_g']),
        allowedWastageG: _d(j['allowed_wastage_g']),
        wastageExceeds: (j['wastage_exceeds_agreement'] ?? false) as bool,
        balanceEffectG: _d(j['balance_effect_g']),
        notes: j['notes'] as String?,
        createdBy: j['created_by'] as int,
        approvedAt: j['approved_at'] as String?,
        rejectedReason: j['rejected_reason'] as String?,
        sequence: _i(j['sequence']),
        entryHash: j['entry_hash'] as String?,
        qrPayload: (j['qr_payload'] ?? '') as String,
        supersededById: _i(j['superseded_by_id']),
        pendingAmendment: j['pending_amendment'] == null ? null : Amendment.fromJson(Map<String, dynamic>.from(j['pending_amendment'] as Map)),
        can: Map<String, dynamic>.from((j['can'] ?? {}) as Map).map((k, v) => MapEntry(k, v == true)),
        createdAt: (j['created_at'] ?? '') as String,
      );

  bool get canApprove => can['approve'] == true;
  bool get canAmend => can['amend'] == true;
}

class Draft {
  final String? type;
  final int? counterpartyId;
  final double? grossG;
  final int? fineness;
  final double? wastageG;
  final List<String> missing;
  final String rawText;
  final int? suggestedJobId;

  Draft({this.type, this.counterpartyId, this.grossG, this.fineness, this.wastageG, required this.missing, required this.rawText, this.suggestedJobId});

  factory Draft.fromJson(Map<String, dynamic> j) {
    final job = j['suggested_job'] as Map?;
    return Draft(
      type: j['type'] as String?,
      counterpartyId: _i(j['counterparty_id']),
      grossG: j['gross_weight_g'] == null ? null : _d(j['gross_weight_g']),
      fineness: _i(j['purity_fineness']),
      wastageG: j['wastage_g'] == null ? null : _d(j['wastage_g']),
      missing: List<String>.from((j['missing'] ?? const []) as List),
      rawText: (j['raw_text'] ?? '') as String,
      suggestedJobId: job != null && (job['open_jobs'] as num) == 1 ? (job['id'] as num).toInt() : null,
    );
  }
}

String grams(double v, [int digits = 3]) => '${v.toStringAsFixed(digits)} g';

double fineOf(double grossG, int fineness) => ((grossG * 1000 * fineness / 1000).round()) / 1000;
