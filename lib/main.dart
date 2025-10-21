import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const TaskApp());

class TaskApp extends StatefulWidget {
  const TaskApp({super.key});
  @override
  State<TaskApp> createState() => _TaskAppState();
}

class _TaskAppState extends State<TaskApp> {
  ThemeMode _mode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final dark = prefs.getBool('darkMode') ?? false;
    setState(() {
      _mode = dark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  Future<void> _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final toDark = _mode != ThemeMode.dark;
    await prefs.setBool('darkMode', toDark);
    setState(() {
      _mode = toDark ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task Manager',
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: Colors.deepPurple, brightness: Brightness.dark),
      themeMode: _mode,
      debugShowCheckedModeBanner: false,
      home: TaskListScreen(onToggleTheme: _toggleTheme, isDark: _mode == ThemeMode.dark),
    );
  }
}

enum Priority { high, medium, low }

class Task {
  String name;
  bool done;
  Priority priority;

  Task({required this.name, this.done = false, this.priority = Priority.low});

  Map<String, dynamic> toMap() => {
        'name': name,
        'done': done,
        'priority': priority.index,
      };

  factory Task.fromMap(Map<String, dynamic> m) => Task(
        name: m['name'] as String,
        done: (m['done'] as bool?) ?? false,
        priority: Priority.values[(m['priority'] as int?)?.clamp(0, 2) ?? 2],
      );
}

class TaskListScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final bool isDark;
  const TaskListScreen({super.key, required this.onToggleTheme, required this.isDark});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final _nameCtrl = TextEditingController();
  Priority _newPriority = Priority.medium;
  final List<Task> _tasks = [];

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  // Persistence
  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('tasks_json');
    if (raw == null) return;
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    setState(() {
      _tasks
        ..clear()
        ..addAll(list.map(Task.fromMap));
      _sort();
    });
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final data = jsonEncode(_tasks.map((t) => t.toMap()).toList());
    await prefs.setString('tasks_json', data);
  }

  // CRUD helpers 
  void _sort() {
    int pVal(Priority p) => switch (p) { Priority.high => 3, Priority.medium => 2, Priority.low => 1 };
    _tasks.sort((a, b) {
      final byPriority = pVal(b.priority).compareTo(pVal(a.priority));
      if (byPriority != 0) return byPriority;
      // Keep incomplete before complete (optional nicety)
      if (a.done != b.done) return a.done ? 1 : -1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  Future<void> _addTask() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _tasks.add(Task(name: name, priority: _newPriority));
      _nameCtrl.clear();
      _newPriority = Priority.medium;
      _sort();
    });
    await _saveTasks();
  }

  Future<void> _toggleDone(int index, bool? value) async {
    setState(() {
      _tasks[index].done = value ?? false;
      _sort();
    });
    await _saveTasks();
  }

  Future<void> _deleteTask(int index) async {
    setState(() {
      _tasks.removeAt(index);
    });
    await _saveTasks();
  }

  Future<void> _changePriority(int index, Priority p) async {
    setState(() {
      _tasks[index].priority = p;
      _sort();
    });
    await _saveTasks();
  }

  // Simple label/icon helpers
  String _pLabel(Priority p) => switch (p) { Priority.high => 'High', Priority.medium => 'Medium', Priority.low => 'Low' };
  Icon _pIcon(Priority p) => switch (p) {
        Priority.high => const Icon(Icons.priority_high, color: Colors.red),
        Priority.medium => const Icon(Icons.flag, color: Colors.orange),
        Priority.low => const Icon(Icons.low_priority, color: Colors.green),
      };

  Color _chipColor(Priority p, BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    return switch (p) {
      Priority.high => scheme.errorContainer,
      Priority.medium => scheme.tertiaryContainer,
      Priority.low => scheme.secondaryContainer,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Manager — CW-03'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: widget.isDark ? 'Light Mode' : 'Dark Mode',
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDark ? Icons.wb_sunny : Icons.dark_mode),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Column(
          children: [
            //  Add row
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Task name',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _addTask(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<Priority>(
                    value: _newPriority,
                    decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Priority'),
                    items: Priority.values
                        .map((p) => DropdownMenuItem(value: p, child: Text(_pLabel(p))))
                        .toList(),
                    onChanged: (p) => setState(() => _newPriority = p ?? Priority.medium),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _addTask,
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                    style: ElevatedButton.styleFrom(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _tasks.isEmpty
                  ? const Center(child: Text('No tasks yet. Add one!'))
                  : ListView.separated(
                      itemCount: _tasks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final t = _tasks[index];
                        return Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            border: Border.all(color: Theme.of(context).dividerColor),
                          ),
                          child: ListTile(
                            leading: Checkbox(value: t.done, onChanged: (v) => _toggleDone(index, v)),
                            title: Text(
                              t.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                decoration: t.done ? TextDecoration.lineThrough : null,
                                color: t.done ? Theme.of(context).colorScheme.onSurface.withOpacity(0.6) : null,
                              ),
                            ),
                            subtitle: Row(
                              children: [
                                const Text('Priority: '),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _chipColor(t.priority, context),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _pIcon(t.priority),
                                      const SizedBox(width: 6),
                                      Text(_pLabel(t.priority)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DropdownButton<Priority>(
                                  value: t.priority,
                                  underline: const SizedBox.shrink(),
                                  items: Priority.values
                                      .map((p) => DropdownMenuItem(
                                            value: p,
                                            child: Row(children: [_pIcon(p), const SizedBox(width: 6), Text(_pLabel(p))]),
                                          ))
                                      .toList(),
                                  onChanged: (p) => _changePriority(index, p ?? t.priority),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_forever, color: Colors.red),
                                  onPressed: () => _deleteTask(index),
                                  tooltip: 'Delete',
                                ),
                              ],
                            ),
                          ),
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