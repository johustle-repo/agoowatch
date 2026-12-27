import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class CommunityAdvisories extends StatelessWidget {
  const CommunityAdvisories({super.key});
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('advisories')
            .where('active', isEqualTo: true)
            .limit(20)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Community advisories are currently unavailable.'),
            );
          }
          final docs = snapshot.data?.docs ?? [];
          return Column(
            children: docs.map((doc) {
              final data = doc.data();
              final color = data['severity'] == 'critical'
                  ? Colors.red
                  : data['severity'] == 'warning'
                  ? Colors.orange
                  : Colors.blue;
              return Card(
                color: color.withValues(alpha: .08),
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(Icons.campaign_outlined, color: color),
                  title: Text('${data['title'] ?? 'Community advisory'}'),
                  subtitle: Text('${data['message'] ?? ''}'),
                ),
              );
            }).toList(),
          );
        },
      );
}
