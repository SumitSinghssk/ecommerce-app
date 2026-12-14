import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/repositories/auth_repository.dart';
import '../../../../data/repositories/saved_products_repository.dart';
import '../../../../domain/models/store_config.dart';
import '../../../../routing/routes.dart';
import '../../../core/layout/breakpoints.dart';

/// Account hub: sign-in state, orders, addresses, wishlist, help.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<StoreConfig>();
    final wishlistCount = context.select<WishlistRepository, int>((w) => w.count);
    final signedIn = context.select<AuthRepository, bool>((a) => a.isSignedIn);
    Future<void> openSite(String path) async {
      if (config.siteUrl.isEmpty) return;
      await launchUrl(Uri.parse(config.siteUrl).resolve(path), mode: LaunchMode.externalApplication);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: MaxWidth(
        maxWidth: 720,
        child: ListView(
          padding: EdgeInsets.all(WindowSize.of(context).gutter),
          children: [
            _ProfileCard(config: config),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  if (signedIn) ...[
                    ListTile(
                      leading: const Icon(Icons.receipt_long_outlined),
                      title: const Text('My orders'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(Routes.orders),
                    ),
                    ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: const Text('Saved addresses'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(Routes.addresses),
                    ),
                  ],
                  ListTile(
                    leading: const Icon(Icons.favorite_border),
                    title: const Text('Wishlist'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (wishlistCount > 0) Badge(label: Text('$wishlistCount')),
                      const Icon(Icons.chevron_right),
                    ]),
                    onTap: () => context.push(Routes.wishlist),
                  ),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: const Text('Track an order'),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => openSite('track-order'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: const Text('FAQs'),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => openSite('faqs'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.mail_outline),
                    title: const Text('Contact us'),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => openSite('contact-us'),
                  ),
                ],
              ),
            ),
            if (config.phones.isNotEmpty || config.emails.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    for (final phone in config.phones)
                      ListTile(
                        leading: const Icon(Icons.call_outlined),
                        title: Text(phone),
                        onTap: () => launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', ''))),
                      ),
                    for (final email in config.emails)
                      ListTile(
                        leading: const Icon(Icons.alternate_email),
                        title: Text(email),
                        onTap: () => launchUrl(Uri(scheme: 'mailto', path: email)),
                      ),
                  ],
                ),
              ),
            ],
            if (signedIn) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  await context.read<AuthRepository>().logout();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Signed out')));
                  }
                },
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.config});
  final StoreConfig config;

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<AuthRepository>().customer;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: customer == null ? scheme.surfaceContainerHigh : scheme.primary,
              foregroundColor: customer == null ? scheme.onSurfaceVariant : scheme.onPrimary,
              child: customer == null
                  ? const Icon(Icons.person_outline)
                  : Text(customer.firstName.characters.first.toUpperCase(), style: text.titleLarge?.copyWith(color: scheme.onPrimary)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: customer == null
                    ? [
                        Text('Welcome to ${config.siteName}', style: text.titleMedium),
                        Text('Sign in to check out and track orders.', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ]
                    : [
                        Text('Hi, ${customer.firstName}', style: text.titleMedium),
                        Text(customer.email ?? customer.phone ?? '', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                      ],
              ),
            ),
            if (customer == null)
              FilledButton(onPressed: () => context.push(Routes.login), child: const Text('Sign in')),
          ],
        ),
      ),
    );
  }
}
