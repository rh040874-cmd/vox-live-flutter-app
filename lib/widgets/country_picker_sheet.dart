import 'package:material_ui/material_ui.dart';
import '../data/iso_countries.dart';

class CountryPickerSheet extends StatefulWidget {
  final String? selectedCode;
  final bool allowWorldwide;
  final String title;
  final ValueChanged<IsoCountry> onSelected;

  const CountryPickerSheet({
    super.key,
    this.selectedCode,
    this.allowWorldwide = false,
    this.title = 'Select Country / Region',
    required this.onSelected,
  });

  static Future<IsoCountry?> show(
    BuildContext context, {
    String? selectedCode,
    bool allowWorldwide = false,
    String title = 'Select Country / Region',
  }) {
    return showModalBottomSheet<IsoCountry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => CountryPickerSheet(
        selectedCode: selectedCode,
        allowWorldwide: allowWorldwide,
        title: title,
        onSelected: (country) => Navigator.of(ctx).pop(country),
      ),
    );
  }

  @override
  State<CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<CountryPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedSelected = IsoCountries.normalizeCode(widget.selectedCode);
    final List<IsoCountry> matches = IsoCountries.search(_query);
    final List<IsoCountry> listItems = [
      if (widget.allowWorldwide &&
          (_query.trim().isEmpty ||
              IsoCountries.worldwideName.toLowerCase().contains(_query.trim().toLowerCase()) ||
              IsoCountries.worldwideCode.toLowerCase().contains(_query.trim().toLowerCase())))
        IsoCountries.worldwideFilter,
      ...matches,
    ];

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 16,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.public_rounded, color: Color(0xFF00E5FF), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  '${IsoCountries.all.length} ISO regions',
                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: Colors.white54, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Search country name or ISO code (e.g. PK, US)...',
                        hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child: const Icon(Icons.close_rounded, color: Colors.white54, size: 16),
                    ),
                ],
              ),
            ),
            if (_query.trim().isEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: IsoCountries.popular.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final item = IsoCountries.popular[idx];
                    final isSel = normalizedSelected == item.code;
                    return GestureDetector(
                      onTap: () => widget.onSelected(item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFF8A2BE2).withValues(alpha: 0.35) : const Color(0xFF1E1742),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSel ? const Color(0xFF00E5FF) : Colors.white12,
                          ),
                        ),
                        child: Text(
                          '${item.flagEmoji} ${item.code}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: listItems.isEmpty
                  ? const Center(
                      child: Text(
                        'No matching ISO-3166 country found.',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    )
                  : ListView.separated(
                      itemCount: listItems.length,
                      separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                      itemBuilder: (_, idx) {
                        final country = listItems[idx];
                        final isChosen = normalizedSelected == country.code ||
                            (widget.allowWorldwide &&
                                normalizedSelected.isEmpty &&
                                country.code == IsoCountries.worldwideCode);
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          leading: Text(country.flagEmoji, style: const TextStyle(fontSize: 20)),
                          title: Text(
                            country.name,
                            style: TextStyle(
                              color: isChosen ? const Color(0xFF00E5FF) : Colors.white,
                              fontWeight: isChosen ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                country.code,
                                style: const TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (isChosen) ...[
                                const SizedBox(width: 8),
                                const Icon(Icons.check_circle_rounded, color: Color(0xFF00E5FF), size: 16),
                              ],
                            ],
                          ),
                          onTap: () => widget.onSelected(country),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
