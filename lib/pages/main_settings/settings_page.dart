import 'package:catharsis_cards/pages/account_settings/acount_settings_page.dart';
import 'package:catharsis_cards/services/subscription_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../provider/auth_provider.dart';
import '../../provider/theme_provider.dart';
import '../../provider/app_state_provider.dart';
import 'package:url_launcher/url_launcher.dart' show canLaunchUrl, launchUrl, LaunchMode;
import '../theme_settings/theme_settings_page.dart';
import '../liked_cards/liked_cards_widget.dart';
import '../subscription_plans/subscription_plans_page.dart';
import '../tutorial_page/tutorial_page.dart';
import 'package:catharsis_cards/services/account_deletion_service.dart';
import '../../provider/streak_provider.dart';
import 'daily_question_settings_page.dart';

class SettingsMenuPage extends ConsumerWidget {
  const SettingsMenuPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authService = ref.read(authServiceProvider);
    final theme = Theme.of(context);
    final customTheme = theme.extension<CustomThemeExtension>();
    // Show "Account" section only for users with email/password sign-in
    final authState = ref.watch(authStateProvider);
    final bool showAccount = authState.maybeWhen(
      data: (user) => user?.providerData.any((p) => p.providerId == 'password') ?? false,
      orElse: () => false,
    );
    
    return Scaffold(
      body: Stack(
        children: [
          // Theme-aware background
          Container(
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              image: (customTheme?.showBackgroundTexture ?? false) && 
                     (customTheme?.backgroundImagePath != null)
                  ? DecorationImage(
                      image: AssetImage(customTheme!.backgroundImagePath!),
                      fit: BoxFit.cover,
                      opacity: 0.3,
                    )
                  : null,
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with back button
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.arrow_back_ios, color: theme.iconTheme.color, size: 22),
                        onPressed: () => Navigator.pop(context),
                      ),
                      SizedBox(width: 16),
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontFamily: 'Runtime',
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.titleLarge?.color,
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Settings Options
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                      SizedBox(height: 16),

                            
                      // Customize Theme
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: Icons.palette_outlined,
                        title: 'App appearance',
                        assetIcon: 'assets/images/spirituality_icon.png',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ThemeSettingsPage(),
                            ),
                          );
                        },
                      ),
                      
                      SizedBox(height: 16),
                      
                      // Saved Cards
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: FontAwesomeIcons.heart,
                        title: 'Saved',
                        assetIcon: 'assets/images/saved_icon.png',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => LikedCardsWidget(),
                            ),
                          );
                        },
                      ),
                      
                      SizedBox(height: 16),

                      // Question of the day (daily notification)
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: Icons.wb_sunny_outlined,
                        title: 'Question of the day',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const DailyQuestionSettingsPage(),
                            ),
                          );
                        },
                      ),

                      SizedBox(height: 16),

                      // Account Settings (visible only for email/password users)
                      if (showAccount)
                        _buildSettingsItem(
                          context: context,
                          theme: theme,
                          icon: Icons.person,
                          title: 'Account',
                          assetIcon: 'assets/images/profile_icon.png',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AccountSettingsPage(),
                              ),
                            );
                          },
                        ),
                      if (showAccount)
                        SizedBox(height: 16),

                     _buildSettingsItem(
  context: context,
  theme: theme,
  icon: Icons.subscriptions_outlined,
  title: 'Subscription',
  assetIcon: null,
  onTap: () {
    final service = ref.read(subscriptionServiceProvider);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SubscriptionPlansPage(
          subscriptionService: service,
          onMonthlyPurchase: () {
            Navigator.pop(context, true);
          },
          onAnnualPurchase: () {
            Navigator.pop(context, true);
          },
        ),
      ),
    );
  },
),

                      SizedBox(height: 16),

                      SizedBox(height: 40),
                      Divider(color: theme.brightness == Brightness.dark ? Colors.white24 : Colors.grey[300]),
                      SizedBox(height: 20),

                      
                      // Tutorial
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: FontAwesomeIcons.circleQuestion,
                        title: 'Tutorial',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const TutorialPage(),
                            ),
                          );
                        },
                      ),

                      SizedBox(height: 16),

                      // Log Out
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: Icons.logout,
                        title: 'Log out',
                        assetIcon: 'assets/images/logout_icon.png',
                        isRed: true,
                        onTap: () async {
                          // Show confirmation bottom sheet
                          final shouldLogout = await showModalBottomSheet<bool>(
                            context: context,
                            backgroundColor: Colors.transparent,
                            builder: (context) => Container(
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(20),
                                  topRight: Radius.circular(20),
                                ),
                              ),
                              padding: EdgeInsets.all(20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 4,
                                    margin: EdgeInsets.only(bottom: 20),
                                    decoration: BoxDecoration(
                                      color: theme.brightness == Brightness.dark 
                                          ? Colors.grey[600] 
                                          : Colors.grey[300],
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  Text(
                                    'Log out',
                                    style: TextStyle(
                                      fontFamily: 'Runtime',
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: theme.textTheme.titleLarge?.color,
                                    ),
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    'Are you sure you want to log out?',
                                    style: TextStyle(
                                      fontFamily: 'Runtime',
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: theme.brightness == Brightness.dark 
                                          ? Colors.grey[400] 
                                          : Colors.grey[600],
                                    ),
                                  ),
                                  SizedBox(height: 24),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextButton(
                                          onPressed: () => Navigator.pop(context, false),
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.symmetric(vertical: 16),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                              side: BorderSide(
                                                color: theme.brightness == Brightness.dark 
                                                    ? Colors.grey[600]! 
                                                    : Colors.grey[300]!
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            'Cancel',
                                            style: TextStyle(
                                              fontFamily: 'Runtime',
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: theme.brightness == Brightness.dark 
                                                  ? Colors.grey[300] 
                                                  : Colors.grey[700],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 16),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () => Navigator.pop(context, true),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: customTheme?.preferenceButtonColor ?? theme.primaryColor,
                                            padding: EdgeInsets.symmetric(vertical: 16),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: Text(
                                            'Log out',
                                            style: TextStyle(
                                              fontFamily: 'Runtime',
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: MediaQuery.of(context).padding.bottom + 20),
                                ],
                              ),
                            ),
                          );
                          
                          
                          if (shouldLogout == true) {
                            try {
                              // Show loading indicator
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) => WillPopScope(
                                  onWillPop: () async => false,
                                  child: Center(
                                    child: CircularProgressIndicator(
                                      color: theme.extension<CustomThemeExtension>()?.preferenceButtonColor ?? theme.primaryColor,
                                    ),
                                  ),
                                ),
                              );

                              // Clear user-specific data before invalidating providers
                              final cardStateNotifier = ref.read(cardStateProvider.notifier);
                              await cardStateNotifier.clearUserData();

                              // Reset streak so a new user starts fresh
                              await ref.read(streakProvider.notifier).reset();

                              // Sign out (this will trigger navigation via router)
                              await authService.signOut();
                              
                              // Don't manually navigate - let the router handle it
                              // The auth state change will trigger the router to redirect to login
                              
                            } catch (e) {
                              // Only pop the loading dialog if context is still mounted
                              if (context.mounted) {
                                Navigator.of(context, rootNavigator: true).pop(); // Pop loading dialog only
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Error signing out: ${e.toString()}',
                                      style: TextStyle(fontFamily: 'Runtime'),
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          }
                        },
                      ),

                       // Delete Account
                       SizedBox(height: 16),
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: Icons.delete_forever,
                        title: 'Delete account',
                        isRed: true,
                        onTap: () async {
                          // Hand off the whole flow (confirmation + loading + deletion + navigation) to the service
                          await AccountDeletionService().deleteAccountFlow(context);
                        },
                      ),

                      SizedBox(height: 16),
                      _buildSettingsItem(
                        context: context,
                        theme: theme,
                        icon: Icons.privacy_tip,
                        title: 'Privacy Policy',
                        onTap: () async {
                          final Uri url = Uri.parse('https://catharsisdev.github.io/CatharsisCardsPrivacyPolicy/');
                          if (await canLaunchUrl(url)) {
                            await launchUrl(
                              url,
                              mode: LaunchMode.externalApplication,
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Could not open privacy policy.',
                                  style: TextStyle(fontFamily: 'Runtime'),
                                ),
                              ),
                            );
                          }
                        },
                      ),

                          ]),
                        ),
                      ),

                      // Social channels — pinned to bottom on large screens,
                      // scrolls naturally on small/dense screens
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 40, top: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Follow us',
                                  style: TextStyle(
                                    fontFamily: 'Runtime',
                                    fontSize: 13,
                                    letterSpacing: 1.2,
                                    color: Colors.grey[500],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _buildSocialButton(
                                      icon: FontAwesomeIcons.tiktok,
                                      url: 'https://www.tiktok.com/@findyourcatharsis',
                                      brandColor: const Color(0xFF010101),
                                      context: context,
                                    ),
                                    const SizedBox(width: 14),
                                    _buildSocialButton(
                                      icon: FontAwesomeIcons.instagram,
                                      url: 'https://www.instagram.com/catharsisposts/',
                                      gradient: const LinearGradient(
                                        begin: Alignment.bottomLeft,
                                        end: Alignment.topRight,
                                        colors: [
                                          Color(0xFFFEDA77),
                                          Color(0xFFF58529),
                                          Color(0xFFDD2A7B),
                                          Color(0xFF8134AF),
                                        ],
                                      ),
                                      context: context,
                                    ),
                                    const SizedBox(width: 14),
                                    _buildSocialButton(
                                      icon: FontAwesomeIcons.youtube,
                                      url: 'https://www.youtube.com/@catharsisxyz',
                                      brandColor: const Color(0xFFFF0000),
                                      context: context,
                                    ),
                                    const SizedBox(width: 14),
                                    _buildSocialButton(
                                      icon: FontAwesomeIcons.xTwitter,
                                      url: 'https://x.com/catharsisxyz',
                                      brandColor: const Color(0xFF000000),
                                      border: Border.all(color: const Color(0xFF333333), width: 2),
                                      context: context,
                                    ),
                                    const SizedBox(width: 14),
                                    _buildSocialButton(
                                      icon: FontAwesomeIcons.pinterest,
                                      url: 'https://au.pinterest.com/findyourcatharsis/',
                                      brandColor: const Color(0xFFE60023),
                                      context: context,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialButton({
    required dynamic icon,
    required String url,
    required BuildContext context,
    Color? brandColor,
    Gradient? gradient,
    BoxBorder? border,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(28),
      onTap: () async {
        final uri = Uri.parse(url);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not open link.', style: TextStyle(fontFamily: 'Runtime')),
            ),
          );
        }
      },
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: gradient == null ? brandColor : null,
          gradient: gradient,
          shape: BoxShape.circle,
          border: border,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: FaIcon(
            icon,
            size: 22,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsItem({
    required BuildContext context,
    required ThemeData theme,
    required dynamic icon,
    required String title,
    required VoidCallback onTap,
    bool isRed = false,
    String? assetIcon,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: assetIcon != null
                  ? ClipRect(
                      child: Align(
                        alignment: Alignment.center,
                        child: Transform.scale(
                          // Boost only this asset which has extra transparent padding
                          scale: assetIcon!.contains('spirituality_icon') ? 2.0 : 1.0,
                          child: Image.asset(
                            assetIcon,
                            width: 24,
                            height: 24,
                            fit: BoxFit.contain,
                            color: isRed ? Colors.red : theme.iconTheme.color,
                          ),
                        ),
                      ),
                    )
                  : ((icon as dynamic)?.fontFamily
                                  ?.toString()
                                  .contains('FontAwesome') ==
                              true
                          ? FaIcon(
                              icon,
                              color: isRed ? Colors.red : theme.iconTheme.color,
                              size: 24,
                            )
                          : Icon(
                              icon as IconData,
                              color: isRed ? Colors.red : theme.iconTheme.color,
                              size: 24,
                            )),
            ),
            SizedBox(width: 16),
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Runtime',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isRed ? Colors.red : theme.textTheme.bodyMedium?.color,
              ),
            ),
            Spacer(),
            Icon(
              Icons.arrow_forward_ios,
              color: theme.brightness == Brightness.dark ? Colors.grey[400] : Colors.grey,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}