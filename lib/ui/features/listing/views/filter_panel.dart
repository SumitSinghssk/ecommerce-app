import 'package:flutter/material.dart';

import '../../../../domain/models/catalog.dart';
import '../../../core/widgets/price.dart';

/// Filter controls built from the facets the backend computed for the
/// current listing (price range, stock, rating, brands, tags, categories).
class FilterPanel extends StatelessWidget {
  const FilterPanel({
    super.key,
    required this.facets,
    required this.query,
    required this.onChanged,
    this.showCategories = true,
  });

  final ListingFacets facets;
  final ListingQuery query;
  final ValueChanged<ListingQuery> onChanged;
  final bool showCategories;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    Widget heading(String label) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(label, style: text.titleSmall),
        );

    Widget chips(List<FacetValue> values, bool Function(FacetValue) selected, void Function(FacetValue, bool) toggle) =>
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final v in values)
              FilterChip(
                label: Text(v.count > 0 ? '${v.label} (${v.count})' : v.label),
                selected: selected(v),
                labelStyle: TextStyle(color: selected(v) ? Theme.of(context).colorScheme.onPrimary : null),
                onSelected: (on) => toggle(v, on),
              ),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (facets.hasPriceRange) ...[
          heading('Price'),
          _PriceRange(facets: facets, query: query, onChanged: onChanged),
        ],
        if (facets.inStockCount > 0)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('In stock only'),
            value: query.inStock,
            onChanged: (v) => onChanged(query.copyWith(inStock: v)),
          ),
        if (showCategories && facets.categories.length > 1) ...[
          heading('Category'),
          chips(
            facets.categories,
            (v) => query.category == v.value,
            (v, on) => onChanged(query.copyWith(category: () => on ? v.value : null)),
          ),
        ],
        if (facets.ratings.isNotEmpty) ...[
          heading('Customer rating'),
          chips(
            facets.ratings,
            (v) => query.rating == v.value,
            (v, on) => onChanged(query.copyWith(rating: () => on ? v.value : null)),
          ),
        ],
        for (final group in facets.variants) ...[
          heading(group.label),
          chips(
            group.values,
            (v) => query.variants[group.key]?.contains(v.value) ?? false,
            (v, on) => onChanged(query.copyWith(variants: ListingQuery.toggle(query.variants, group.key, v.value, on))),
          ),
        ],
        if (facets.brands.isNotEmpty) ...[
          heading('Brand'),
          chips(
            facets.brands,
            (v) => query.brands.contains(v.value),
            (v, on) => onChanged(query.copyWith(
              brands: on ? {...query.brands, v.value} : ({...query.brands}..remove(v.value)),
            )),
          ),
        ],
        for (final group in facets.specs) ...[
          heading(group.label),
          chips(
            group.values,
            (v) => query.specs[group.key]?.contains(v.value) ?? false,
            (v, on) => onChanged(query.copyWith(specs: ListingQuery.toggle(query.specs, group.key, v.value, on))),
          ),
        ],
        if (facets.tags.isNotEmpty) ...[
          heading('Tags'),
          chips(
            facets.tags,
            (v) => query.tags.contains(v.value),
            (v, on) => onChanged(query.copyWith(
              tags: on ? {...query.tags, v.value} : ({...query.tags}..remove(v.value)),
            )),
          ),
        ],
      ],
    );
  }
}

class _PriceRange extends StatefulWidget {
  const _PriceRange({required this.facets, required this.query, required this.onChanged});

  final ListingFacets facets;
  final ListingQuery query;
  final ValueChanged<ListingQuery> onChanged;

  @override
  State<_PriceRange> createState() => _PriceRangeState();
}

class _PriceRangeState extends State<_PriceRange> {
  late RangeValues _values;

  double get _min => widget.facets.priceMin.toDouble();
  double get _max => widget.facets.priceMax.toDouble();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _PriceRange old) {
    super.didUpdateWidget(old);
    if (old.query.minPrice != widget.query.minPrice || old.query.maxPrice != widget.query.maxPrice || old.facets != widget.facets) {
      _sync();
    }
  }

  void _sync() {
    _values = RangeValues(
      (widget.query.minPrice?.toDouble() ?? _min).clamp(_min, _max),
      (widget.query.maxPrice?.toDouble() ?? _max).clamp(_min, _max),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        RangeSlider(
          min: _min,
          max: _max,
          values: _values,
          labels: RangeLabels(formatMoney(context, _values.start), formatMoney(context, _values.end)),
          onChanged: (v) => setState(() => _values = v),
          onChangeEnd: (v) => widget.onChanged(widget.query.copyWith(
            minPrice: () => v.start <= _min ? null : v.start.floor(),
            maxPrice: () => v.end >= _max ? null : v.end.ceil(),
          )),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatMoney(context, _values.start)),
            Text(formatMoney(context, _values.end)),
          ],
        ),
      ],
    );
  }
}
