import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../state/data.dart';
import 'common.dart';

const _palette = ['#F97316', '#3B82F6', '#EC4899', '#8B5CF6', '#EAB308', '#14B8A6', '#EF4444', '#10B981', '#64748B'];
const _icons = ['restaurant', 'directions_car', 'shopping_bag', 'school', 'movie', 'home', 'favorite',
  'receipt_long', 'pets', 'flight', 'fitness_center', 'work', 'payments', 'category'];

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    return DefaultTabController(
      length: 2,
      child: Builder(builder: (context) {
        final tabs = DefaultTabController.of(context);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Danh mục'),
            bottom: const TabBar(tabs: [Tab(text: 'Chi tiêu'), Tab(text: 'Thu nhập')]),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _edit(context, ref, kind: tabs.index == 0 ? 'expense' : 'income'),
            child: const Icon(Icons.add),
          ),
          body: AsyncBody<List<Json>>(
            value: cats,
            onRetry: () => ref.invalidate(categoriesProvider),
            builder: (all) => TabBarView(children: [
              for (final kind in ['expense', 'income'])
                ListView(padding: const EdgeInsets.only(bottom: 96), children: [
                  for (final c in all.where((c) => c['kind'] == kind))
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: colorOf(c['color'] as String).withOpacity(0.15),
                        child: Icon(iconOf(c['icon'] as String), color: colorOf(c['color'] as String)),
                      ),
                      title: Text(c['name'] as String),
                      subtitle: c['is_system'] == true ? const Text('Mặc định') : null,
                      trailing: c['is_system'] == true
                          ? null
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _edit(context, ref, kind: kind, existing: c)),
                              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, ref, c)),
                            ]),
                    ),
                ]),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Json c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Xóa "${c['name']}"?'),
        content: const Text('Giao dịch thuộc danh mục này sẽ chuyển thành "Chưa phân loại".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await dio.delete('/categories/${c['id']}');
      refreshAll(ref);
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e), error: true);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, {required String kind, Json? existing}) async {
    final name = TextEditingController(text: existing?['name'] as String? ?? '');
    String color = existing?['color'] as String? ?? _palette.first;
    String icon = existing?['icon'] as String? ?? 'category';
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Danh mục mới' : 'Sửa danh mục'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Tên danh mục')),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in _palette)
                  GestureDetector(
                    onTap: () => setS(() => color = c),
                    child: CircleAvatar(
                        radius: 14, backgroundColor: colorOf(c),
                        child: color == c ? const Icon(Icons.check, size: 16, color: Colors.white) : null),
                  ),
              ]),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final i in _icons)
                  ChoiceChip(
                      label: Icon(iconOf(i), size: 18), selected: icon == i, onSelected: (_) => setS(() => icon = i)),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final n = name.text.trim();
    if (n.isEmpty) {
      if (context.mounted) snack(context, 'Tên danh mục không được để trống', error: true);
      return;
    }
    try {
      if (existing == null) {
        await dio.post('/categories', data: {'kind': kind, 'name': n, 'icon': icon, 'color': color});
      } else {
        await dio.patch('/categories/${existing['id']}', data: {'name': n, 'icon': icon, 'color': color});
      }
      refreshAll(ref);
    } catch (e) {
      if (context.mounted) snack(context, errMsg(e), error: true);
    }
  }
}
