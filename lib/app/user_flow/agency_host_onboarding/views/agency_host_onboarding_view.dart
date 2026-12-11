import 'package:qobo_one_live/app/user_flow/role_application/role_application_view.dart';
import 'package:qobo_one_live/repo/agency/role_application_repo.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/agency_host_onboarding_controller.dart';

class AgencyHostOnboardingView extends GetView<AgencyHostOnboardingController> {
  const AgencyHostOnboardingView({super.key});
  @override
  Widget build(BuildContext context) => Obx(() {
    // Agency and Super Admin add a host from the User Portal for now.
    // if (controller.isFromAgencyOwner.value ||
    //     controller.isFromSuperAdmin.value) {
    //   return RoleApplicationView(
    //     role: ApplicationRole.host,
    //     initialCode: controller.agencyCodeController.text,
    //     lockCode: controller.isAgencyCodeLocked.value,
    //     forAnotherUser: true,
    //   );
    // }
    if (controller.isFromAgencyOwner.value ||
        controller.isFromSuperAdmin.value) {
      return const Scaffold(body: SizedBox.shrink());
    }
    if (controller.isAgencyCodePrefilling.value) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return RoleApplicationView(
      role: ApplicationRole.host,
      initialCode: controller.agencyCodeController.text,
      lockCode: controller.isAgencyCodeLocked.value,
    );
  });
}
