import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/country_code.dart';
import '../../widgets/sl_text_field.dart';

/// Shown right after a new social sign-in when the account has no phone on
/// file yet. Collects the number, then hands off into the same
/// VerifyPhoneScreen the email signup flow already uses.
class ConfirmPhoneScreen extends StatefulWidget {
  const ConfirmPhoneScreen({super.key});

  @override
  State<ConfirmPhoneScreen> createState() => _ConfirmPhoneScreenState();
}

class _ConfirmPhoneScreenState extends State<ConfirmPhoneScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  CountryCode _country = CountryCode.us;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    final signup = context.read<SignupController>();
    signup.draft.phone = '${_country.dialCode}${_phone.text.trim().replaceAll(RegExp(r'\D'), '')}';
    signup.isCompletingSocialProfile = true;
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.verifyPhone);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            const SLHeader(
              title: "What's your number?",
              subtitle: "We'll text you a code to verify it",
              radius: 28,
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SLFieldLabel('Phone Number'),
                        CountryCodeChip(
                          country: _country,
                          onTap: () async {
                            final picked = await pickCountryCode(context, _country);
                            if (picked != null) setState(() => _country = picked);
                          },
                        ),
                      ],
                    ),
                    SLTextField(
                      controller: _phone,
                      icon: Icons.phone_iphone_rounded,
                      hint: '5551234567',
                      prefixText: '${_country.dialCode}  ',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      validator: (v) => Validators.phoneForCountry(v, _country),
                      onSubmitted: (_) => _continue(),
                    ),
                    const SizedBox(height: 22),
                    SLPrimaryButton('Continue', onTap: _continue),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
