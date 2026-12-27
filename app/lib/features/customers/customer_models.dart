class CustomerModel {
  const CustomerModel({
    required this.id,
    required this.familyGroupId,
    required this.isFamilyPrimary,
    required this.name,
    this.relationship,
    required this.phone,
    required this.phoneLast4,
    required this.hasSmartphone,
    this.notes,
    required this.measurementRecheckMonths,
    required this.isArchived,
  });

  final String id;
  final String familyGroupId;
  final bool isFamilyPrimary;
  final String name;
  final String? relationship;
  final String phone;
  final String phoneLast4;
  final bool hasSmartphone;
  final String? notes;
  final int measurementRecheckMonths;
  final bool isArchived;

  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    return CustomerModel(
      id: json['id'] as String,
      familyGroupId: json['familyGroupId'] as String,
      isFamilyPrimary: json['isFamilyPrimary'] as bool? ?? true,
      name: json['name'] as String? ?? '',
      relationship: json['relationship'] as String?,
      phone: json['phone'] as String? ?? '',
      phoneLast4: json['phoneLast4'] as String? ?? '0000',
      hasSmartphone: json['hasSmartphone'] as bool? ?? false,
      notes: json['notes'] as String?,
      measurementRecheckMonths:
          json['measurementRecheckMonths'] as int? ?? 6,
      isArchived: json['isArchived'] as bool? ?? false,
    );
  }
}

class TemplateFieldModel {
  const TemplateFieldModel({
    required this.fieldKey,
    required this.labelEn,
    required this.labelTa,
    required this.sortOrder,
    required this.isRequired,
  });

  final String fieldKey;
  final String labelEn;
  final String labelTa;
  final int sortOrder;
  final bool isRequired;

  String label(bool isTa) => isTa && labelTa.isNotEmpty ? labelTa : labelEn;

  factory TemplateFieldModel.fromJson(Map<String, dynamic> json) {
    return TemplateFieldModel(
      fieldKey: json['fieldKey'] as String,
      labelEn: json['labelEn'] as String? ?? '',
      labelTa: json['labelTa'] as String? ?? '',
      sortOrder: json['sortOrder'] as int? ?? 0,
      isRequired: json['isRequired'] as bool? ?? false,
    );
  }
}

class TemplateModel {
  const TemplateModel({
    required this.id,
    required this.nameEn,
    required this.nameTa,
    required this.garmentCode,
    required this.isSystem,
    required this.fields,
  });

  final String id;
  final String nameEn;
  final String nameTa;
  final String garmentCode;
  final bool isSystem;
  final List<TemplateFieldModel> fields;

  String name(bool isTa) => isTa && nameTa.isNotEmpty ? nameTa : nameEn;

  factory TemplateModel.fromJson(Map<String, dynamic> json) {
    final fieldsList = (json['fields'] as List<dynamic>? ?? [])
        .map((e) => TemplateFieldModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return TemplateModel(
      id: json['id'] as String,
      nameEn: json['nameEn'] as String? ?? '',
      nameTa: json['nameTa'] as String? ?? '',
      garmentCode: json['garmentCode'] as String? ?? 'custom',
      isSystem: json['isSystem'] as bool? ?? false,
      fields: fieldsList,
    );
  }
}

class MeasurementModel {
  const MeasurementModel({
    required this.id,
    required this.customerId,
    required this.templateId,
    required this.versionNumber,
    required this.unitUsed,
    required this.values,
    this.notes,
    required this.templateNameEn,
    required this.templateNameTa,
    required this.snapshotFields,
    required this.takenAt,
    required this.recheckDueAt,
    required this.isRecheckDue,
  });

  final String id;
  final String customerId;
  final String templateId;
  final int versionNumber;
  final String unitUsed;
  final Map<String, double> values;
  final String? notes;
  final String templateNameEn;
  final String templateNameTa;
  final List<TemplateFieldModel> snapshotFields;
  final DateTime takenAt;
  final DateTime recheckDueAt;
  final bool isRecheckDue;

  String templateName(bool isTa) =>
      isTa && templateNameTa.isNotEmpty ? templateNameTa : templateNameEn;

  factory MeasurementModel.fromJson(Map<String, dynamic> json) {
    final rawValues = (json['values'] as Map<String, dynamic>? ?? {});
    final parsedValues = <String, double>{};
    for (final entry in rawValues.entries) {
      final v = entry.value;
      if (v is num) parsedValues[entry.key] = v.toDouble();
    }

    final snapshot =
        (json['templateSnapshot'] as Map<String, dynamic>? ?? {});
    final snapFields = (snapshot['fields'] as List<dynamic>? ?? [])
        .map((e) => TemplateFieldModel.fromJson(e as Map<String, dynamic>))
        .toList();

    return MeasurementModel(
      id: json['id'] as String,
      customerId: json['customerId'] as String,
      templateId: json['templateId'] as String,
      versionNumber: json['versionNumber'] as int? ?? 1,
      unitUsed: json['unitUsed'] as String? ?? 'in',
      values: parsedValues,
      notes: json['notes'] as String?,
      templateNameEn: snapshot['nameEn'] as String? ?? 'Garment',
      templateNameTa: snapshot['nameTa'] as String? ?? '',
      snapshotFields: snapFields,
      takenAt: DateTime.parse(json['takenAt'] as String),
      recheckDueAt: DateTime.parse(json['recheckDueAt'] as String),
      isRecheckDue: json['isRecheckDue'] as bool? ?? false,
    );
  }
}

class RecheckDueItem {
  const RecheckDueItem({
    required this.customerId,
    required this.customerName,
    required this.phoneLast4,
    this.relationship,
    required this.templateNameEn,
    required this.templateNameTa,
    required this.takenAt,
    required this.recheckDueAt,
  });

  final String customerId;
  final String customerName;
  final String phoneLast4;
  final String? relationship;
  final String templateNameEn;
  final String templateNameTa;
  final DateTime takenAt;
  final DateTime recheckDueAt;

  String templateName(bool isTa) =>
      isTa && templateNameTa.isNotEmpty ? templateNameTa : templateNameEn;

  factory RecheckDueItem.fromJson(Map<String, dynamic> json) {
    final snapshot =
        (json['templateSnapshot'] as Map<String, dynamic>? ?? {});
    return RecheckDueItem(
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String? ?? '',
      phoneLast4: json['phoneLast4'] as String? ?? '0000',
      relationship: json['relationship'] as String?,
      templateNameEn: snapshot['nameEn'] as String? ?? 'Garment',
      templateNameTa: snapshot['nameTa'] as String? ?? '',
      takenAt: DateTime.parse(json['takenAt'] as String),
      recheckDueAt: DateTime.parse(json['recheckDueAt'] as String),
    );
  }
}
