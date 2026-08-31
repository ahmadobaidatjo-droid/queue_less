import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/queue_cubit.dart';
import '../cubit/queue_state.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../../auth/presentation/cubit/auth_state.dart';
import '../../../../core/enums/enums.dart';
import '../../../../core/utils/input_sanitizer.dart';
import '../../../../core/utils/validation_limits.dart';
import '../../../../core/utils/validators.dart';

class CreateQueuePage extends StatefulWidget {
  const CreateQueuePage({super.key});

  @override
  State<CreateQueuePage> createState() => _CreateQueuePageState();
}

class _CreateQueuePageState extends State<CreateQueuePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _estimatedTimeController = TextEditingController(text: '5');
  final _countersController = TextEditingController(text: '1');
  QueueCategory _selectedCategory = QueueCategory.other;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _estimatedTimeController.dispose();
    _countersController.dispose();
    super.dispose();
  }

  void _onCreate() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final authState = context.read<AuthCubit>().state;
    if (authState is! Authenticated) return;

    final location = InputSanitizer.sanitizeText(_locationController.text);

    context.read<QueueCubit>().createQueue(
      name: InputSanitizer.sanitizeText(_nameController.text),
      description: InputSanitizer.sanitizeText(_descriptionController.text),
      category: _selectedCategory,
      leaderId: authState.user.id,
      leaderName: authState.user.name,
      estimatedServiceTimeMinutes:
          int.tryParse(_estimatedTimeController.text.trim()) ?? 5,
      serviceCounters: int.tryParse(_countersController.text.trim()) ?? 1,
      location: location.isEmpty ? null : location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocListener<QueueCubit, QueueState>(
      listener: (context, state) {
        if (state.successMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.successMessage!)),
          );
          context.read<QueueCubit>().clearMessages();
          Navigator.of(context).pop();
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: theme.colorScheme.error,
            ),
          );
          context.read<QueueCubit>().clearMessages();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Create Queue')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  maxLength: ValidationLimits.maxQueueNameLength,
                  validator: Validators.queueName,
                  decoration: const InputDecoration(
                    labelText: 'Queue Name',
                    prefixIcon: Icon(Icons.label_outlined),
                    hintText: 'e.g., Reception Counter 1',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  textInputAction: TextInputAction.next,
                  maxLines: 3,
                  maxLength: ValidationLimits.maxDescriptionLength,
                  validator: Validators.queueDescription,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    prefixIcon: Icon(Icons.description_outlined),
                    hintText: 'Brief description of this queue',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<QueueCategory>(
                  initialValue: _selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: QueueCategory.values.map((category) {
                    return DropdownMenuItem(
                      value: category,
                      child: Row(
                        children: [
                          Icon(category.icon,
                              size: 20, color: category.color),
                          const SizedBox(width: 8),
                          Text(category.displayName),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedCategory = value);
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _estimatedTimeController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  maxLength: 3,
                  validator: Validators.estimatedServiceMinutes,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Service Time (minutes)',
                    prefixIcon: Icon(Icons.timer_outlined),
                    hintText: '5',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _countersController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  maxLength: 2,
                  validator: Validators.serviceCounters,
                  decoration: const InputDecoration(
                    labelText: 'Number of Service Providers',
                    prefixIcon: Icon(Icons.handshake_outlined),
                    hintText: '1',
                    counterText: '',
                    helperText:
                        'How many customers can be served in parallel '
                        '(e.g. doctors, tellers).',
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _locationController,
                  textInputAction: TextInputAction.done,
                  maxLength: ValidationLimits.maxLocationLength,
                  validator: Validators.location,
                  decoration: const InputDecoration(
                    labelText: 'Location (Optional)',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    hintText: 'e.g., Building A, Floor 2',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 32),
                BlocBuilder<QueueCubit, QueueState>(
                  buildWhen: (p, c) => p.isCreatingQueue != c.isCreatingQueue,
                  builder: (context, state) {
                    return ElevatedButton.icon(
                      onPressed: state.isCreatingQueue ? null : _onCreate,
                      icon: state.isCreatingQueue
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.add_circle_outline),
                      label: Text(
                        state.isCreatingQueue ? 'Creating...' : 'Create Queue',
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
