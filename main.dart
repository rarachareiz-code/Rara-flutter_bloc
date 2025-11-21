import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

void main() {
  runApp(MyApp());
}

// ----------------- MODEL -----------------
class Item {
  final String id;
  final String title;
  final bool isDone;

  Item({required this.id, required this.title, this.isDone = false});

  Item toggleDone() => Item(id: id, title: title, isDone: !isDone);

  Map<String, dynamic> toMap() => {"id": id, "title": title, "isDone": isDone};

  factory Item.fromMap(Map<String, dynamic> map) {
    return Item(id: map["id"], title: map["title"], isDone: map["isDone"]);
  }
}

// ----------------- REPOSITORY -----------------
class ItemRepository {
  static const String storageKey = "items_data";

  Future<void> saveItems(List<Item> items) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString(
      storageKey,
      jsonEncode(items.map((e) => e.toMap()).toList()),
    );
  }

  Future<List<Item>> loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(storageKey);
    if (jsonString == null) return [];
    final List decoded = jsonDecode(jsonString);
    return decoded.map((e) => Item.fromMap(e)).toList();
  }
}

// ----------------- CUBIT & STATE -----------------
class ItemState {
  final List<Item> items;
  final bool isLoading;
  ItemState({required this.items, this.isLoading = false});

  ItemState copyWith({List<Item>? items, bool? isLoading}) {
    return ItemState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class ItemCubit extends Cubit<ItemState> {
  final ItemRepository repository;
  final uuid = Uuid();

  ItemCubit(this.repository) : super(ItemState(items: [])) {
    loadItems();
  }

  Future<void> loadItems() async {
    emit(state.copyWith(isLoading: true));
    final items = await repository.loadItems();
    emit(state.copyWith(items: items, isLoading: false));
  }

  void addItem(String title) {
    final newItem = Item(id: uuid.v4(), title: title);
    _saveAndEmit([...state.items, newItem]);
  }

  void toggleItem(String id) {
    final updated = state.items
        .map((e) => e.id == id ? e.toggleDone() : e)
        .toList();
    _saveAndEmit(updated);
  }

  void deleteItem(String id) {
    final updated = state.items.where((e) => e.id != id).toList();
    _saveAndEmit(updated);
  }

  void _saveAndEmit(List<Item> updated) {
    repository.saveItems(updated);
    emit(state.copyWith(items: updated));
  }
}

// ----------------- APP -----------------
class MyApp extends StatelessWidget {
  final ItemRepository repo = ItemRepository();
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: BlocProvider(
        create: (_) => ItemCubit(repo),
        child: BlocBuilder<ItemCubit, ItemState>(
          builder: (context, state) {
            return Scaffold(
              appBar: AppBar(title: Text("Todo with Bloc")),
              body: state.isLoading
                  ? Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: state.items.length,
                      itemBuilder: (context, index) {
                        final item = state.items[index];
                        return ListTile(
                          title: Text(
                            item.title,
                            style: TextStyle(
                              decoration: item.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          leading: Checkbox(
                            value: item.isDone,
                            onChanged: (_) =>
                                context.read<ItemCubit>().toggleItem(item.id),
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.delete),
                            onPressed: () =>
                                context.read<ItemCubit>().deleteItem(item.id),
                          ),
                        );
                      },
                    ),
              floatingActionButton: FloatingActionButton(
                child: Icon(Icons.add),
                onPressed: () => _showAddDialog(context),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showAddDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Add Item"),
        content: TextField(controller: controller),
        actions: [
          TextButton(
            onPressed: () {
              controller.clear();
              Navigator.pop(context);
            },
            child: Text("Cancel"),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                context.read<ItemCubit>().addItem(controller.text.trim());
              }
              controller.clear();
              Navigator.pop(context);
            },
            child: Text("Add"),
          ),
        ],
      ),
    );
  }
}
