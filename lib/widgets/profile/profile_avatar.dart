import 'package:flutter/material.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:habitt/util/user_identity.dart';
import 'package:provider/provider.dart';

/// The user's photo, else the one of their Google account, else the first
/// letter of [name].
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final photo = context.watch<ProfileProvider>().photo;
    final accountPhoto = watchAccount(context)?.photoURL;
    final letter = Center(
      child: Text(
        // a visible character, which an emoji has several units for
        name.characters.first.toUpperCase(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 30,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

    return Container(
      height: 80,
      width: 80,
      decoration: const BoxDecoration(
        color: Colors.teal,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child:
            photo != null
                ? Image(image: photo, fit: BoxFit.cover, gaplessPlayback: true)
                : accountPhoto != null
                ? Image.network(
                  accountPhoto,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => letter,
                )
                : letter,
      ),
    );
  }
}
