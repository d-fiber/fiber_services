// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_services/fiber_services.dart';
import 'package:fiber_services_example/src/jobs/count_job.dart';
import 'package:fiber_services_example/src/jobs/hash_job.dart';
import 'package:flutter/material.dart';

/// The buttons that enqueue jobs, and the counts of the jobs by state.
final class JobsPage extends StatelessWidget {
  /// The page.
  const JobsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jobs')),
    body: ListView(
      children: [
        _Count(label: 'Pending', count: Jobs.pending.count),
        _Count(label: 'Done', count: Jobs.done.count),
        ListTile(
          title: const Text('Count to 5'),
          onTap: () => Jobs.enqueue(task: const CountJob(target: 5)),
        ),
        ListTile(
          title: const Text('Count to 5, once'),
          subtitle: const Text('A second tap gives back the same job.'),
          onTap: () =>
              Jobs.enqueue(task: const CountJob(target: 5, isUnique: true)),
        ),
        ListTile(
          title: const Text('Count to 3 after a failure'),
          onTap: () =>
              Jobs.enqueue(task: const CountJob(target: 3, failsOnce: true)),
        ),
        ListTile(
          title: const Text('Count to 3 in 10 seconds'),
          onTap: () => Jobs.enqueue(
            task: const CountJob(target: 3),
            runAt: DateTime.now().add(const Duration(seconds: 10)),
          ),
        ),
        ListTile(
          title: const Text('Hash 8 MB in the background'),
          subtitle: const Text('Computed in a worker isolate.'),
          onTap: () => Jobs.enqueue(task: const HashJob(8)),
        ),
      ],
    ),
  );
}

final class _Count extends StatelessWidget {
  final String label;
  final JobsObservable<int> count;

  const _Count({required this.label, required this.count});

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    initialData: count.value,
    stream: count.stream,
    builder: (context, snapshot) =>
        ListTile(title: Text('$label: ${snapshot.data}')),
  );
}
