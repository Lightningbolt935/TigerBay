import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/data/models/user_model.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/bookings/providers/booking_provider.dart';
import 'package:tigerbay_app/features/home/providers/branch_gallery_provider.dart';
import 'package:tigerbay_app/features/home/providers/branch_provider.dart'
    as bp;
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/features/home/screens/home_screen.dart';
import 'package:tigerbay_app/features/notifications/providers/user_notifications_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleBranch = Branch(
    id: 1,
    title: 'TigerBay Kingsbury',
    name: 'TigerBay Kingsbury',
    imageUrl: '',
  );

  test('SelectedBranchNotifier initializes without reading uninitialized state',
      () {
    final container = ProviderContainer(
      overrides: [
        bp.branchListProvider.overrideWith((ref) => Stream.value([sampleBranch])),
        bp.userProfileProvider.overrideWith((ref) async => {
              'last_selected_branch_id': sampleBranch.id,
            }),
      ],
    );
    addTearDown(container.dispose);

    // Must not throw Bad state: Tried to read the state of an uninitialized provider
    final initial = container.read(bp.selectedBranchProvider);
    expect(initial, isNull);

    container
        .read(bp.selectedBranchProvider.notifier)
        .changeBranch(sampleBranch);
    expect(
      container.read(bp.selectedBranchProvider)?.id,
      equals(sampleBranch.id),
    );
  });

  testWidgets('HomeScreen renders cleanly for an active member without errors',
      (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const activeProfile = UserProfile(
      id: 'user_123',
      email: 'vip@tigerbay.co.uk',
      fullName: 'Snehil Sahay',
      membershipStatus: 'active',
      membershipTierId: 3,
      stripsBalance: 420,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          branchesProvider
              .overrideWith((ref) => Stream.value([sampleBranch])),
          bp.branchListProvider
              .overrideWith((ref) => Stream.value([sampleBranch])),
          bp.userProfileProvider
              .overrideWith((ref) async => {'last_selected_branch_id': 1}),
          userProfileProvider.overrideWithValue(activeProfile),
          membershipTiersProvider.overrideWith((ref) => Stream.value(const [
                MembershipTier(
                  id: 3,
                  name: 'Gold',
                  tierLevel: 3,
                  price: 49.99,
                  stripsPerBooking: 30,
                  benefits: ['VIP Priority'],
                ),
              ])),
          userBookingsStreamProvider.overrideWith((ref) => Stream.value([])),
          unreadNotificationCountProvider.overrideWithValue(0),
          branchGalleryProvider
              .overrideWith((ref, id) => Stream.value(const [])),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.bySemanticsLabel('TigerBay'), findsOneWidget);
    expect(find.text('Reserve a Table'), findsOneWidget);
    expect(find.textContaining('GOLD'), findsOneWidget);
    expect(find.textContaining('420 Stripes'), findsOneWidget);
  });
}
