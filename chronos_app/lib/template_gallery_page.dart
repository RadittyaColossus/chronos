import 'package:flutter/material.dart';
import 'models/template_model.dart';
import 'models/template_api_service.dart';

class TemplateGalleryPage extends StatefulWidget {
  final CameraTemplate? currentTemplate;

  const TemplateGalleryPage({super.key, this.currentTemplate});

  @override
  State<TemplateGalleryPage> createState() => _TemplateGalleryPageState();
}

class _TemplateGalleryPageState extends State<TemplateGalleryPage> {
  List<CameraTemplate> _templates = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchTemplates();
  }

  Future<void> _fetchTemplates() async {
    final fetched = await TemplateApiService.fetchAllTemplates();
    setState(() {
      _templates = fetched;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Template Gallery',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2A5EE8)))
          : _templates.isEmpty
              ? _buildEmptyState()
              : _buildGallery(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Belum ada template.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildGallery() {
    return RefreshIndicator(
      onRefresh: _fetchTemplates,
      color: const Color(0xFF2A5EE8),
      child: GridView.builder(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 20,
          childAspectRatio: 0.75, // Taller cards to mock phone screen proportions
        ),
        itemCount: _templates.length,
        itemBuilder: (context, index) {
          final tpl = _templates[index];
          final bool isCurrent = widget.currentTemplate?.id == tpl.id || tpl.isActive;
          
          return GestureDetector(
            onTap: () {
              // Return the selected template back to the camera page
              Navigator.pop(context, tpl);
            },
            child: _buildTemplateCard(tpl, isCurrent),
          );
        },
      ),
    );
  }

  Widget _buildTemplateCard(CameraTemplate tpl, bool isCurrent) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: isCurrent ? Border.all(color: const Color(0xFF2A5EE8), width: 3) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Preview Canvas Mockup
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  // Placeholder representing the template box
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Container(
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        color: tpl.getBoxColor().withOpacity(1.0),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 3,
                            height: double.infinity,
                            decoration: BoxDecoration(
                              color: tpl.getAccentColor(),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(8),
                                bottomLeft: Radius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(height: 6, width: 40, color: tpl.getTextColor().withOpacity(0.5)),
                                const SizedBox(height: 4),
                                Container(height: 4, width: double.infinity, color: tpl.getTextColor().withOpacity(0.3)),
                                const SizedBox(height: 4),
                                Container(height: 4, width: 60, color: tpl.getPicColor().withOpacity(0.8)),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Card Details
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF0F0F0))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tpl.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _buildColorBadge(tpl.getBoxColor().withOpacity(1.0)),
                    const SizedBox(width: 4),
                    _buildColorBadge(tpl.getAccentColor()),
                    const Spacer(),
                    if (isCurrent)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEADB29).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('AKTIF', style: TextStyle(fontSize: 9, color: Color(0xFFB8A900), fontWeight: FontWeight.bold)),
                      )
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildColorBadge(Color color) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey.shade300, width: 1),
      ),
    );
  }
}
