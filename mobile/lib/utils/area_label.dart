/// The public "area" shown to every worker on the Job Board for a posted job.
///
/// The exact address is revealed only after an offer is accepted, so this must never
/// contain the street. With commas ("12 Maple St, Austin, TX 78701") only the last
/// city/state segments are kept; without commas ("12 Maple St Austin TX 78701") only a
/// trailing state + ZIP, or a ZIP alone, because there is no reliable way to find where
/// the street ends.
const _states = {
  'AL', 'AK', 'AZ', 'AR', 'CA', 'CO', 'CT', 'DE', 'DC', 'FL', 'GA', 'HI', 'ID', 'IL', 'IN', 'IA', 'KS', 'KY', 'LA',
  'ME', 'MD', 'MA', 'MI', 'MN', 'MS', 'MO', 'MT', 'NE', 'NV', 'NH', 'NJ', 'NM', 'NY', 'NC', 'ND', 'OH', 'OK', 'OR',
  'PA', 'RI', 'SC', 'SD', 'TN', 'TX', 'UT', 'VT', 'VA', 'WA', 'WV', 'WI', 'WY',
};

String publicAreaLabel(String address) {
  final text = address.trim();
  if (text.isEmpty) return 'Local area';

  if (text.contains(',')) {
    final parts = text.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return 'Local area';
    final keep = parts.length >= 3 ? 2 : parts.length - 1;
    return parts.sublist(parts.length - keep).join(', ');
  }

  final stateZip = RegExp(r'\b([A-Za-z]{2})\s+(\d{5})(?:-\d{4})?$').firstMatch(text);
  if (stateZip != null && _states.contains(stateZip.group(1)!.toUpperCase())) {
    return '${stateZip.group(1)!.toUpperCase()} ${stateZip.group(2)}';
  }
  final zip = RegExp(r'\b(\d{5})(?:-\d{4})?$').firstMatch(text);
  if (zip != null) return 'Near ${zip.group(1)}';
  return 'Local area';
}
