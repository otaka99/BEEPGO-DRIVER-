enum ServiceType { towing, repairCenter, spareParts }

String serviceTypeToString(ServiceType type) {
  switch (type) {
    case ServiceType.towing:
      return 'towing';
    case ServiceType.repairCenter:
      return 'repair_center';
    case ServiceType.spareParts:
      return 'spare_parts';
  }
}

ServiceType stringToServiceType(String str) {
  switch (str) {
    case 'towing':
      return ServiceType.towing;
    case 'repair_center':
      return ServiceType.repairCenter;
    case 'spare_parts':
      return ServiceType.spareParts;
    default:
      return ServiceType.towing;
  }
}
