import 'package:flutter/foundation.dart';

@immutable
class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.hasPassword = false,
    this.whatsappOffers = false,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final bool emailVerified;
  final bool phoneVerified;
  final bool hasPassword;
  final bool whatsappOffers;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

/// Sign-in options the store admin has enabled.
@immutable
class LoginMethods {
  const LoginMethods({
    this.methods = const ['email'],
    this.primary = 'email',
    this.otpLength = 6,
    this.otpResendSeconds = 30,
    this.askName = true,
    this.askEmail = 'optional',
    this.googleClientId,
  });

  final List<String> methods;
  final String primary;
  final int otpLength;
  final int otpResendSeconds;
  final bool askName;

  /// `off`, `optional` or `required`.
  final String askEmail;
  final String? googleClientId;

  bool get email => methods.contains('email');
  bool get phone => methods.contains('otp');
  bool get google => methods.contains('google') && googleClientId != null;
}

/// What the app should show after a sign-in request.
@immutable
sealed class AuthStep {
  const AuthStep();
}

class SignedIn extends AuthStep {
  const SignedIn(this.customer);
  final Customer customer;
}

class VerifyEmailStep extends AuthStep {
  const VerifyEmailStep({required this.email, this.message});
  final String email;
  final String? message;
}

class PhoneOtpStep extends AuthStep {
  const PhoneOtpStep({required this.phone, this.maskedPhone, this.retryIn = 30, this.length = 6, this.message});
  final String phone;
  final String? maskedPhone;
  final int retryIn;
  final int length;
  final String? message;
}

class ProfileStep extends AuthStep {
  const ProfileStep({this.askName = true, this.askEmail = 'optional'});
  final bool askName;
  final String askEmail;
}

class MessageStep extends AuthStep {
  const MessageStep(this.message);
  final String message;
}

@immutable
class Address {
  const Address({
    this.id,
    this.label,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.address,
    required this.city,
    required this.state,
    required this.postalCode,
    this.country = 'IN',
    this.isDefault = false,
  });

  final int? id;
  final String? label;
  final String firstName;
  final String lastName;
  final String phone;
  final String address;
  final String city;
  final String state;
  final String postalCode;
  final String country;
  final bool isDefault;

  String get fullName => '$firstName $lastName'.trim();
  String get oneLine => [address, city, '$state $postalCode'.trim()].where((s) => s.isNotEmpty).join(', ');

  /// Field names match the website's address and order forms.
  Map<String, dynamic> toJson() => {
        if (label != null && label!.isNotEmpty) 'label': label,
        'first_name': firstName,
        'last_name': lastName,
        'phone': phone,
        'address': address,
        'city': city,
        'state': state,
        'postal_code': postalCode,
        'country': country,
        'is_default': isDefault,
      };

  @override
  bool operator ==(Object other) => other is Address && other.id == id && other.oneLine == oneLine && other.phone == phone;

  @override
  int get hashCode => Object.hash(id, oneLine, phone);
}
