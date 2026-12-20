import 'dart:convert';

Map<String, dynamic> asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : <String, dynamic>{};

class User {
  const User({
    required this.id,
    required this.role,
    required this.firstName,
    required this.lastName,
    required this.email,
    required     this.phone,
    this.nationalId = '',
    required this.status,
    this.agency = '',
    this.staffId = '',
    this.unit = '',
    this.onDuty = true,
    this.settings = const {},
    this.hasIdDocument = false,
    this.profilePhotoPath = '',
  });

  final String id;
  final String role;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String nationalId;
  final String status;
  final String agency;
  final String staffId;
  final String unit;
  final bool onDuty;
  final Map<String, dynamic> settings;
  final bool hasIdDocument;
  final String profilePhotoPath;

  String get fullName => '$firstName $lastName'.trim();
  String get initials {
    final first = firstName.isNotEmpty ? firstName[0] : '';
    final last = lastName.isNotEmpty ? lastName[0] : '';
    return '$first$last'.toUpperCase();
  }

  Map<String, dynamic> get notifications => asMap(settings['notifications']);

  bool get trainingMode => settings['training_mode'] == true;

  Map<String, List<String>> get patterns {
    final raw = asMap(settings['sos_patterns']);
    return raw.map(
      (key, value) => MapEntry(
        key,
        (value as List?)?.map((e) => e.toString()).toList() ?? const [],
      ),
    );
  }

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id']?.toString() ?? '',
    role: json['role']?.toString() ?? 'user',
    firstName: json['first_name']?.toString() ?? '',
    lastName: json['last_name']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
    nationalId: json['national_id']?.toString() ?? '',
    status: json['status']?.toString() ?? 'active',
    agency: json['agency']?.toString() ?? '',
    staffId: json['staff_id']?.toString() ?? '',
    unit: json['unit']?.toString() ?? '',
    onDuty: json['on_duty'] == true,
    settings: asMap(json['settings']),
    hasIdDocument: json['has_id_document'] == true,
    profilePhotoPath: json['profile_photo_path']?.toString() ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role,
    'first_name': firstName,
    'last_name': lastName,
    'email': email,
    'phone': phone,
    'national_id': nationalId,
    'status': status,
    'agency': agency,
    'staff_id': staffId,
    'unit': unit,
    'on_duty': onDuty,
    'settings': settings,
    'has_id_document': hasIdDocument,
    'profile_photo_path': profilePhotoPath,
  };
}

class IncidentUpdate {
  const IncidentUpdate({
    required this.status,
    required this.note,
    required this.actorName,
    required this.createdAt,
  });

  final String status;
  final String note;
  final String actorName;
  final DateTime? createdAt;

  factory IncidentUpdate.fromJson(Map<String, dynamic> json) => IncidentUpdate(
    status: json['status']?.toString() ?? '',
    note: json['note']?.toString() ?? '',
    actorName: json['actor_name']?.toString() ?? 'BoaMe',
    createdAt: DateTime.tryParse(
      json['created_at']?.toString() ?? '',
    )?.toLocal(),
  );
}

class Reporter {
  const Reporter({required this.name, required this.phone});
  final String name;
  final String phone;

  factory Reporter.fromJson(Map<String, dynamic> json) => Reporter(
    name: json['name']?.toString() ?? 'Citizen',
    phone: json['phone']?.toString() ?? '',
  );
}

class ResponderRef {
  const ResponderRef({required this.name, required this.unit});
  final String name;
  final String unit;

  factory ResponderRef.fromJson(Map<String, dynamic> json) => ResponderRef(
    name: json['name']?.toString() ?? 'Responder',
    unit: json['unit']?.toString() ?? '',
  );
}

class Attachment {
  const Attachment({
    required this.id,
    required this.filename,
    required this.contentType,
    required this.size,
    this.bytes,
    this.uploading = false,
  });

  final String id;
  final String filename;
  final String contentType;
  final int size;
  final List<int>? bytes;
  final bool uploading;

  bool get isImage => contentType.startsWith('image/');

  Map<String, dynamic> toJson() => {
    'id': id,
    'filename': filename,
    'content_type': contentType,
    'size': size,
  };
}

class Incident {
  const Incident({
    required this.id,
    required this.ref,
    required this.category,
    required this.description,
    required this.status,
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.locationNote,
    this.envelope,
    required this.isTest,
    required this.falseAlarm,
    required this.createdAt,
    this.assignedUnit = '',
    this.etaMinutes = 0,
    this.updates = const [],
    this.attachments = const [],
    this.reporter,
    this.responder,
    this.photoCount = 0,
    this.videoCount = 0,
    this.acceptedAt,
    this.onTheWayAt,
    this.arrivedAt,
    this.closedAt,
    this.cancelledAt,
  });

  final String id;
  final String ref;
  final String category;
  final String description;
  final String status;
  final double lat;
  final double lng;
  final double accuracy;
  final String locationNote;
  /// End-to-end encrypted content. When present, [description], [lat], [lng],
  /// [accuracy] and [locationNote] are only filled in after the device opens
  /// the envelope with its own key.
  final Map<String, dynamic>? envelope;
  final bool isTest;
  final bool falseAlarm;
  final DateTime? createdAt;
  final String assignedUnit;
  final int etaMinutes;
  final List<IncidentUpdate> updates;
  final List<Attachment> attachments;
  final Reporter? reporter;
  final ResponderRef? responder;
  final int photoCount;
  final int videoCount;
  final DateTime? acceptedAt;
  final DateTime? onTheWayAt;
  final DateTime? arrivedAt;
  final DateTime? closedAt;
  final DateTime? cancelledAt;

  bool get isActive =>
      status == 'pending' ||
      status == 'accepted' ||
      status == 'on_the_way' ||
      status == 'arrived';

  bool get canCancel => status == 'pending' || status == 'accepted';

  /// True when the content arrived sealed and could not be opened on this
  /// device (for example after reinstalling the app).
  bool get isSealed => envelope != null && description.isEmpty && lat == 0;

  /// Returns a copy carrying content opened from the envelope.
  Incident withContent(Map<String, dynamic> content) => Incident(
    id: id,
    ref: ref,
    category: category,
    description: content['description']?.toString() ?? description,
    status: status,
    lat: (content['lat'] as num?)?.toDouble() ?? lat,
    lng: (content['lng'] as num?)?.toDouble() ?? lng,
    accuracy: (content['accuracy'] as num?)?.toDouble() ?? accuracy,
    locationNote: content['location_note']?.toString() ?? locationNote,
    envelope: envelope,
    isTest: isTest,
    falseAlarm: falseAlarm,
    createdAt: createdAt,
    assignedUnit: assignedUnit,
    etaMinutes: etaMinutes,
    updates: updates,
    attachments: attachments,
    reporter: reporter,
    responder: responder,
    photoCount: photoCount,
    videoCount: videoCount,
    acceptedAt: acceptedAt,
    onTheWayAt: onTheWayAt,
    arrivedAt: arrivedAt,
    closedAt: closedAt,
    cancelledAt: cancelledAt,
  );

  factory Incident.fromJson(Map<String, dynamic> json) => Incident(
    id: json['id']?.toString() ?? '',
    ref: json['ref']?.toString() ?? '',
    category: json['category']?.toString() ?? 'other',
    description: json['description']?.toString() ?? '',
    status: json['status']?.toString() ?? 'pending',
    lat: (json['lat'] as num?)?.toDouble() ?? 0,
    lng: (json['lng'] as num?)?.toDouble() ?? 0,
    accuracy: (json['accuracy'] as num?)?.toDouble() ?? 0,
    locationNote: json['location_note']?.toString() ?? '',
    envelope: json['envelope'] is Map
        ? Map<String, dynamic>.from(json['envelope'] as Map)
        : null,
    isTest: json['is_test'] == true,
    falseAlarm: json['false_alarm'] == true,
    createdAt: DateTime.tryParse(
      json['created_at']?.toString() ?? '',
    )?.toLocal(),
    assignedUnit: json['assigned_unit']?.toString() ?? '',
    etaMinutes: (json['eta_minutes'] as num?)?.toInt() ?? 0,
    updates: (json['updates'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => IncidentUpdate.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    attachments: (json['attachments'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (e) => Attachment(
            id: asMap(e)['id']?.toString() ?? '',
            filename: asMap(e)['filename']?.toString() ?? 'Attachment',
            contentType: asMap(e)['content_type']?.toString() ?? '',
            size: (asMap(e)['size'] as num?)?.toInt() ?? 0,
          ),
        )
        .toList(),
    reporter: json['reporter'] is Map
        ? Reporter.fromJson(Map<String, dynamic>.from(json['reporter'] as Map))
        : null,
    responder: json['responder'] is Map
        ? ResponderRef.fromJson(
            Map<String, dynamic>.from(json['responder'] as Map),
          )
        : null,
    photoCount: (json['photo_count'] as num?)?.toInt() ?? 0,
    videoCount: (json['video_count'] as num?)?.toInt() ?? 0,
    acceptedAt: DateTime.tryParse(
      json['accepted_at']?.toString() ?? '',
    )?.toLocal(),
    onTheWayAt: DateTime.tryParse(
      json['on_the_way_at']?.toString() ?? '',
    )?.toLocal(),
    arrivedAt: DateTime.tryParse(
      json['arrived_at']?.toString() ?? '',
    )?.toLocal(),
    closedAt: DateTime.tryParse(json['closed_at']?.toString() ?? '')?.toLocal(),
    cancelledAt: DateTime.tryParse(
      json['cancelled_at']?.toString() ?? '',
    )?.toLocal(),
  );
}

class Report {
  const Report({
    required this.id,
    required this.ref,
    required this.category,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String ref;
  final String category;
  final String description;
  final String status;
  final DateTime? createdAt;

  factory Report.fromJson(Map<String, dynamic> json) => Report(
    id: json['id']?.toString() ?? '',
    ref: json['ref']?.toString() ?? '',
    category: json['category']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    status: json['status']?.toString() ?? 'in_progress',
    createdAt: DateTime.tryParse(
      json['created_at']?.toString() ?? '',
    )?.toLocal(),
  );
}

String categoryLabel(String category) {
  switch (category) {
    case 'police':
      return 'Police';
    case 'ambulance':
      return 'Ambulance';
    case 'fire':
      return 'Fire Service';
    default:
      return 'General Emergency';
  }
}

String categoryTitle(String category) {
  switch (category) {
    case 'police':
      return 'Police Service';
    case 'ambulance':
      return 'Ambulance Service';
    case 'fire':
      return 'Fire Service';
    default:
      return 'General Emergency';
  }
}

String statusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Pending';
    case 'accepted':
      return 'Accepted';
    case 'on_the_way':
      return 'On the way';
    case 'arrived':
      return 'Arrived';
    case 'closed':
      return 'Closed';
    case 'cancelled':
      return 'Cancelled';
    case 'in_progress':
      return 'In progress';
    case 'resolved':
      return 'Resolved';
    default:
      return 'Pending';
  }
}

String encodeJson(Object value) => jsonEncode(value);

String defaultSosDescription(String category) {
  switch (category) {
    case 'police':
      return 'Urgent police assistance requested. The caller needs immediate help at this location.';
    case 'ambulance':
      return 'Medical emergency. Ambulance and paramedics are urgently needed at this location.';
    case 'fire':
      return 'Fire emergency. Fire and rescue services are urgently needed at this location.';
    default:
      return 'Emergency assistance requested at this location.';
  }
}
