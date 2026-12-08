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
import 'package:fiber_services/src/core/daemon/hub/topic_hub.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_listener.dart';
import 'package:fiber_services/src/core/daemon/hub/topic_mask.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/daemon/fake_device_source.dart';

void main() {
  test('watches the topics with at least one user', () async {
    // Arrange
    final source = FakeDeviceSource();
    final hub = TopicHub(source);

    // Act
    hub
      ..retain(DaemonTopic.battery)
      ..retain(DaemonTopic.battery)
      ..retain(DaemonTopic.network)
      ..release(DaemonTopic.battery);
    await pumpEventQueue();

    // Assert
    expect(hub.watched, {DaemonTopic.battery, DaemonTopic.network});
  });

  test('a topic sleeps when its last user releases it', () async {
    // Arrange
    final source = FakeDeviceSource();
    final hub = TopicHub(source)..retain(DaemonTopic.battery);
    await pumpEventQueue();

    // Act
    hub.release(DaemonTopic.battery);
    await pumpEventQueue();

    // Assert
    expect(source.listened.last, isEmpty);
    expect(hub.state, isNull);
  });

  test('tells its listeners which topics changed', () async {
    // Arrange
    final source = FakeDeviceSource();
    final hub = TopicHub(source)
      ..retain(DaemonTopic.battery)
      ..retain(DaemonTopic.network);
    await pumpEventQueue();
    final changes = <Set<DaemonTopic>>[];
    hub.addListener(
      TopicListener(
        mask: allTopicsMask,
        onChanged: (state, changed) => changes.add(topicsOf(changed)),
      ),
    );

    // Act
    source.emit(fakeDevice(49));

    // Assert
    expect(changes, [
      {DaemonTopic.battery},
    ]);
  });

  test('a read does not change what is watched', () async {
    // Arrange
    final source = FakeDeviceSource();
    final hub = TopicHub(source);

    // Act
    final state = await hub.read({DaemonTopic.battery});
    await pumpEventQueue();

    // Assert
    expect(state?.battery?.level, 50);
    expect(source.listened, isEmpty);
  });

  test('a new topic is read alone, the others keep their value', () async {
    // Arrange
    final source = FakeDeviceSource();
    final hub = TopicHub(source)..retain(DaemonTopic.battery);
    await pumpEventQueue();

    // Act
    hub.retain(DaemonTopic.network);
    await pumpEventQueue();

    // Assert
    expect(source.reads.last, {DaemonTopic.network});
    expect(hub.state?.battery?.level, 50);
    expect(hub.state?.network, fakeEthernet);
  });
}
