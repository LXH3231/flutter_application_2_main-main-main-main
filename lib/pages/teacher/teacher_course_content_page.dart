import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path; 
import 'package:url_launcher/url_launcher.dart'; 
import 'package:open_filex/open_filex.dart'; 
import 'package:path_provider/path_provider.dart'; 
import 'package:http/http.dart' as http; 
import 'package:intl/intl.dart';

import '../../models/course_model.dart';
import '../../services/api_service.dart'; 
import '../../services/file_service.dart';
import '../../services/local_storage.dart';
import '../common/video_player_page.dart'; 

class TeacherCourseContentPage extends StatefulWidget {
  final Course course;
  const TeacherCourseContentPage({super.key, required this.course});

  @override
  State<TeacherCourseContentPage> createState() => _TeacherCourseContentPageState();
}

class _TeacherCourseContentPageState extends State<TeacherCourseContentPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FileService _fileService = FileService();
  
  List _lessons = [];
  List<Map<String, dynamic>> _materials = [];
  List<Assignment> _assignments = [];
  List<CourseMessage> _messages = [];
  
  bool _isLoading = true;

  void _showLoading() {
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
  }

  void _hideLoading() {
    if (Navigator.of(context).canPop()) { Navigator.of(context).pop(); }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future _loadData() async {
    if (!mounted) return; 
    setState(() => _isLoading = true);
    final user = await LocalStorage.getUserInfo();
    
    try {
      final lData = await ApiService.getCourseContent(widget.course.id, user['mId'] ?? '');
      final fData = await _fileService.getFiles(courseId: widget.course.id);
      final aData = await ApiService.getAssignments(widget.course.id);
      final mData = await ApiService.getCourseMessages(widget.course.id);

      if (mounted) {
        setState(() {
          _lessons = lData['lessons'] ?? [];
          if (fData['success'] == true) {
            _materials = List<Map<String, dynamic>>.from(fData['files'] ?? []);
          }
          _assignments = aData.map((j) => Assignment.fromJson(j)).toList();
          _messages = mData;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _confirmDelete({required String title, required String content, required Future<bool> Function() onDelete}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              _showLoading();
              bool success = await onDelete();
              _hideLoading();
              if (success && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleted successfully!'), backgroundColor: Colors.green));
                _loadData();
              } else if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to delete.'), backgroundColor: Colors.red));
              }
            },
            child: const Text("Delete"),
          )
        ],
      ),
    );
  }

  void _createAssignmentDialog() {
    final titleCtrl = TextEditingController();
    DateTime dueDate = DateTime.now().add(const Duration(days: 7));
    File? selectedFile;
    bool isDialogUploading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("New Assignment"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: "Title")),
              const SizedBox(height: 15),
              ElevatedButton.icon(
                icon: Icon(selectedFile == null ? Icons.attach_file : Icons.check_circle, 
                    color: selectedFile == null ? Colors.blue : Colors.green),
                label: Text(selectedFile == null ? "Select Description File" : "File Selected"),
                onPressed: isDialogUploading ? null : () async {
                  final result = await FilePicker.platform.pickFiles(type: FileType.any);
                  if (result != null && result.files.single.path != null) {
                    setDialogState(() => selectedFile = File(result.files.single.path!));
                  }
                },
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context, 
                    initialDate: dueDate, 
                    firstDate: DateTime.now(), 
                    lastDate: DateTime(2030)
                  );
                  if (date != null) setDialogState(() => dueDate = date);
                },
                child: Text("Due: ${dueDate.toString().split(' ')[0]}"),
              ),
              if (isDialogUploading) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
            ],
          ),
          actions: [
            TextButton(onPressed: isDialogUploading ? null : () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: (isDialogUploading || titleCtrl.text.isEmpty || selectedFile == null) ? null : () async {
                setDialogState(() => isDialogUploading = true);
                
                bool success = await ApiService.createAssignmentWithFile(
                  cId: widget.course.id,
                  title: titleCtrl.text,
                  dueDate: dueDate,
                  file: selectedFile!,
                );
                
                setDialogState(() => isDialogUploading = false);
                Navigator.pop(context);
                
                if (success && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Assignment Created!'), 
                    backgroundColor: Colors.green
                  ));
                  _loadData();
                } else if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Failed to create assignment!'), 
                    backgroundColor: Colors.red
                  ));
                }
              },
              child: isDialogUploading 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text("Create"),
            )
          ],
        ),
      ),
    );
  }

  void _addLessonDialog() {
    final nameCtrl = TextEditingController();
    File? selectedVideo;
    bool isDialogUploading = false; 

    showDialog(
      context: context,
      barrierDismissible: false, 
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Add New Lesson"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Lesson Name")),
              const SizedBox(height: 15),
              ElevatedButton.icon(
                icon: Icon(selectedVideo == null ? Icons.video_library : Icons.check_circle, 
                    color: selectedVideo == null ? Colors.blue : Colors.green),
                label: Text(selectedVideo == null ? "Select Video" : "Selected (${path.basename(selectedVideo!.path)})"),
                onPressed: isDialogUploading ? null : () async { 
                  final result = await FilePicker.platform.pickFiles(type: FileType.video);
                  if (result != null && result.files.single.path != null) {
                    setDialogState(() => selectedVideo = File(result.files.single.path!));
                  }
                },
              ),
              if (isDialogUploading) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
            ],
          ),
          actions: [
            TextButton(onPressed: isDialogUploading ? null : () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: (isDialogUploading || selectedVideo == null || nameCtrl.text.isEmpty) ? null : () async {
                setDialogState(() => isDialogUploading = true); 
                final user = await LocalStorage.getUserInfo();
                
                final res = await _fileService.uploadFile(
                  selectedVideo!, path.basename(selectedVideo!.path), 
                  userId: user['mId'] ?? 'unknown', 
                  courseIds: [widget.course.id]
                );
                if (mounted) {
                  if (res['success'] == true) {
                    final addLessonResult = await ApiService.addLesson(
                      cId: widget.course.id, 
                      lName: nameCtrl.text, 
                      videoUrl: res['file_url'], 
                      duration: '0',
                    );
                    if (addLessonResult['success'] == true) {
                      Navigator.pop(context); 
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Uploaded Successfully!"), backgroundColor: Colors.green));
                      _loadData(); 
                    } else {
                      setDialogState(() => isDialogUploading = false); 
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("DB Error: ${addLessonResult['message']}"), backgroundColor: Colors.red));
                    }
                  } else {
                    setDialogState(() => isDialogUploading = false); 
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Upload Failed: ${res['error']}"), backgroundColor: Colors.red));
                  }
                }
              },
              child: isDialogUploading 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                  : const Text("Upload"),
            )
          ],
        ),
      ),
    );
  }

  Future _uploadMaterial() async {
    final result = await FilePicker.platform.pickFiles();
    if (result == null || result.files.single.path == null) return;
    
    _showLoading(); 
    final user = await LocalStorage.getUserInfo();
    File file = File(result.files.single.path!);
    final res = await _fileService.uploadFile(
      file, result.files.single.name, userId: user['mId'] ?? 'unknown', courseIds: [widget.course.id]
    );
    _hideLoading(); 
    if (mounted) {
      if (res['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Material Uploaded!"), backgroundColor: Colors.green));
        _loadData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed: ${res['error']}"), backgroundColor: Colors.red));
      }
    }
  }

  void _addMessageDialog() async {
    final contentCtrl = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("New Message"),
        content: TextField(
          controller: contentCtrl,
          maxLines: 4,
          decoration: const InputDecoration(hintText: "Type announcement...", border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (contentCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              _showLoading();
              final user = await LocalStorage.getUserInfo();
              
              bool success = await ApiService.addCourseMessage(
                widget.course.id, 
                user['mId'] ?? '', 
                contentCtrl.text.trim()
              );
              
              _hideLoading();
              if (success && mounted) {
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message Posted!'), backgroundColor: Colors.green)
                );
              }
            },
            child: const Text("Post"),
          )
        ],
      ),
    );
  }

  Future<void> _downloadAndOpenFile(String fileUrl, String fileName) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text('Downloading $fileName...'), duration: const Duration(seconds: 2)));

    try {
      final Uri uri = Uri.parse(fileUrl);
      final String safeUrl = uri.toString();
      
      debugPrint('📥 Downloading from: $safeUrl');
      debugPrint('📄 File name: $fileName');

      final result = await _fileService.downloadToPrivateDirectory(safeUrl, fileName);
      messenger.hideCurrentSnackBar();

      if (result['success'] == true) {
        final String? downloadedPath = result['path'];
        if (downloadedPath != null) {
          debugPrint('✅ Downloaded to: $downloadedPath');
          final openResult = await OpenFilex.open(downloadedPath);

          if (openResult.type == ResultType.done) {
            debugPrint('✅ File opened successfully.');
          } else {
            debugPrint('❌ Failed to open: ${openResult.message}');
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text("Failed to open file: ${openResult.message}"),
                  backgroundColor: Colors.red,
                  duration: const Duration(seconds: 5),
                ),
              );
            }
          }
        } else {
          debugPrint('❌ File path is null');
          if (mounted) {
            messenger.showSnackBar(
              const SnackBar(content: Text("Download successful but no file path returned."), backgroundColor: Colors.red),
            );
          }
        }
      } else {
        debugPrint('❌ Download failed: ${result['error']}');
        if (mounted) {
          messenger.showSnackBar(
            SnackBar(content: Text("Download failed: ${result['error']}"), backgroundColor: Colors.red, duration: const Duration(seconds: 5)),
          );
        }
      }
    } catch (e) {
      debugPrint("❌ Error: $e");
      messenger.hideCurrentSnackBar();
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text("An error occurred: $e"), backgroundColor: Colors.red, duration: const Duration(seconds: 5)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.course.title),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blue,
          unselectedLabelColor: Colors.grey,
          tabs: const [Tab(text: "Lessons"), Tab(text: "Materials"), Tab(text: "Tasks"), Tab(text: "Messages")],
        ),
      ),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : TabBarView(
        controller: _tabController,
        children: [ _buildLessonList(), _buildMaterialList(), _buildTasksList(), _buildMessageList() ], 
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_tabController.index == 0) {
            _addLessonDialog();
          } else if (_tabController.index == 1) _uploadMaterial();
          else if (_tabController.index == 2) _createAssignmentDialog(); 
          else if (_tabController.index == 3) _addMessageDialog(); 
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildLessonList() {
    if (_lessons.isEmpty) return const Center(child: Text("No video lessons yet."));
    return ListView.builder(
      itemCount: _lessons.length,
      itemBuilder: (ctx, i) {
        final lesson = _lessons[i];
        final videoUrl = lesson['video'];
        final title = lesson['lName'];
        return ListTile(
          leading: const Icon(Icons.play_circle, color: Colors.blue, size: 40),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text("0 min"),
          onTap: () {
            if (videoUrl == null || videoUrl.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Invalid Video URL"), backgroundColor: Colors.red));
              return;
            }
            showModalBottomSheet(
              context: context,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (BuildContext context) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const ListTile(title: Text('Video Playback Options', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                        ListTile(
                          leading: const Icon(Icons.ondemand_video, color: Colors.indigo),
                          title: const Text('Play in App (Recommended)'),
                          onTap: () {
                            Navigator.pop(context); 
                            Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerPage(videoUrl: videoUrl, title: title)));
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.download_for_offline, color: Colors.green),
                          title: const Text('Download & Open (System Player)'),
                          onTap: () {
                            Navigator.pop(context);
                            String safeTitle = title.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
                            String fileName = safeTitle.toLowerCase().endsWith('.mp4') ? safeTitle : '$safeTitle.mp4';
                            _downloadAndOpenFile(videoUrl, fileName);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.delete, color: Colors.red),
                          title: const Text('Delete Lesson', style: TextStyle(color: Colors.red)),
                          onTap: () {
                            Navigator.pop(context);
                            _confirmDelete(
                              title: "Delete Lesson", 
                              content: "Are you sure you want to delete '$title'?", 
                              onDelete: () => ApiService.deleteLesson(lesson['lId'].toString())
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMaterialList() {
    if (_materials.isEmpty) return const Center(child: Text("No materials yet."));
    return ListView.builder(
      itemCount: _materials.length,
      itemBuilder: (ctx, i) {
        final file = _materials[i];
        final fileUrl = file['file_url']; 
        final fileName = file['original_name'] ?? 'File';
        return ListTile(
          leading: const Icon(Icons.description, color: Colors.orange, size: 40),
          title: Text(fileName, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(file['formatted_size'] ?? ''),
          trailing: const Icon(Icons.more_vert),
          onTap: () {
            if (fileUrl == null || fileUrl.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Invalid File URL"), backgroundColor: Colors.red));
              return;
            }
            showModalBottomSheet(
              context: context,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (BuildContext context) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const ListTile(title: Text('File Options', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                        ListTile(
                          leading: const Icon(Icons.download_rounded, color: Colors.blue),
                          title: const Text('Download & Open'),
                          onTap: () {
                            Navigator.pop(context);
                            _downloadAndOpenFile(fileUrl, fileName);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.delete, color: Colors.red),
                          title: const Text('Delete Material', style: TextStyle(color: Colors.red)),
                          onTap: () {
                            Navigator.pop(context);
                            _confirmDelete(
                              title: "Delete Material", 
                              content: "Are you sure you want to delete '$fileName'?", 
                              onDelete: () => ApiService.deleteFile(file['id'].toString())
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildTasksList() {
    if (_assignments.isEmpty) return const Center(child: Text("No assignments yet."));
    return ListView.builder(
      itemCount: _assignments.length,
      itemBuilder: (ctx, i) {
        final task = _assignments[i];
        
        // 檢查 description 是否為一個 URL
        final bool hasDescriptionFile = (task.description.startsWith('http://') || task.description.startsWith('https://'));

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ListTile(
            leading: const Icon(Icons.assignment, color: Colors.teal, size: 36),
            title: Text(task.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Due: ${task.dueDate.toString().split(' ')[0]}"),
                
                // ✅ 從 URL 中擷取真實檔名
                if (hasDescriptionFile)
                  TextButton.icon(
                    icon: const Icon(Icons.insert_drive_file, size: 18),
                    label: const Text("View Task File"),
                    onPressed: () {
                      // 從 URL 中擷取真實的檔名 (包含副檔名)
                      String fileName = "Task_File";
                      try {
                        fileName = Uri.parse(task.description).pathSegments.last;
                      } catch (e) {
                        fileName = "Task_${task.id}.pdf";
                      }
                      _downloadAndOpenFile(task.description, fileName);
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  )
                else if (task.description.isNotEmpty)
                  Text(task.description, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () {
                    _confirmDelete(
                      title: "Delete Task", 
                      content: "Delete task '${task.title}'?", 
                      onDelete: () => ApiService.deleteAssignment(task.id)
                    );
                  },
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (_) => _SubmissionListSheet(taskId: task.id, taskTitle: task.title, parentLoadingCallback: _loadData), 
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessageList() {
    if (_messages.isEmpty) return const Center(child: Text("No messages yet."));
    
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length,
      itemBuilder: (ctx, i) {
        final msg = _messages[i];
        final hongKongTime = msg.createDate.add(const Duration(hours: 8));
        final formatter = DateFormat('yyyy-MM-dd HH:mm');
        final formattedDate = formatter.format(hongKongTime);

        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16, 
                          backgroundColor: Colors.indigo.shade100, 
                          child: const Icon(Icons.person, size: 18, color: Colors.indigo)
                        ),
                        const SizedBox(width: 8),
                        Text(
                          msg.teacherName, 
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          formattedDate,
                          style: TextStyle(color: Colors.grey[600], fontSize: 12)
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                          padding: const EdgeInsets.only(left: 8),
                          constraints: const BoxConstraints(),
                          onPressed: () {
                            _confirmDelete(
                              title: "Delete Message", 
                              content: "Delete this message?", 
                              onDelete: () => ApiService.deleteMessage(msg.msgId)
                            );
                          },
                        )
                      ],
                    )
                  ],
                ),
                const Divider(),
                Text(msg.content, style: const TextStyle(fontSize: 15, height: 1.5)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SubmissionListSheet extends StatefulWidget {
  final String taskId;
  final String taskTitle;
  final VoidCallback parentLoadingCallback; 
  
  const _SubmissionListSheet({
    required this.taskId,
    required this.taskTitle,
    required this.parentLoadingCallback,
  });
  
  @override
  State<_SubmissionListSheet> createState() => _SubmissionListSheetState();
}

class _SubmissionListSheetState extends State<_SubmissionListSheet> {
  List<AssignmentSubmission> _subs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
  }

  void _loadSubmissions() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getSubmissions(widget.taskId);
    if (mounted) {
      setState(() {
        _subs = data.map((j) => AssignmentSubmission.fromJson(j)).toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _downloadAndOpenFile(AssignmentSubmission submission) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      messenger.showSnackBar(SnackBar(content: Text('Downloading ${submission.fileName}...'), duration: const Duration(seconds: 2)));
      final directory = await getTemporaryDirectory();
      final filePath = '${directory.path}/${submission.fileName}';
      final safeUrl = submission.fileUrl.trim().replaceAll(' ', '%20');
      final response = await http.get(Uri.parse(safeUrl));
      if (response.statusCode == 200) {
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        await OpenFilex.open(filePath);
      }
      messenger.hideCurrentSnackBar();
    } catch (e) {
      if(mounted) messenger.showSnackBar(SnackBar(content: Text('Error opening file: $e'), backgroundColor: Colors.red));
    }
  }

  void _showGradeDialog(AssignmentSubmission sub) {
    final gradeCtrl = TextEditingController(text: sub.grade ?? "");
    final feedbackCtrl = TextEditingController(text: sub.feedback ?? "");
    bool isSaving = false;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text("Grade: ${sub.studentName}"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: gradeCtrl,
                decoration: const InputDecoration(labelText: "Grade (e.g. A, 95, Pass)"),
                keyboardType: TextInputType.text,
              ),
              TextField(
                controller: feedbackCtrl,
                decoration: const InputDecoration(labelText: "Feedback"),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx), 
              child: const Text("Cancel")
            ),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                setDialogState(() => isSaving = true); 
                
                bool success = await ApiService.updateAssignmentGrade(
                  subId: sub.subId,
                  grade: gradeCtrl.text,
                  feedback: feedbackCtrl.text,
                );
                
                if (mounted) {
                  setDialogState(() => isSaving = false); 
                  Navigator.pop(ctx); 
                  if (success) {
                    _loadSubmissions(); 
                    widget.parentLoadingCallback(); 
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Grade saved!"), backgroundColor: Colors.green));
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Failed to save grade."), backgroundColor: Colors.red));
                  }
                }
              },
              child: isSaving ? const SizedBox(width:20, height:20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Save"),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text("Submissions: ${widget.taskTitle}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          const Divider(),
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : _subs.isEmpty 
                ? const Center(child: Text("No submissions yet"))
                : ListView.builder(
                    itemCount: _subs.length,
                    itemBuilder: (ctx, i) {
                      final sub = _subs[i];
                      final bool isGraded = sub.grade != null && sub.grade!.isNotEmpty;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isGraded ? Colors.green : Colors.grey[300],
                            child: Icon(isGraded ? Icons.check : Icons.person, color: Colors.white),
                          ),
                          title: Text(sub.studentName, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(isGraded ? "Grade: ${sub.grade} (Feedback: ${sub.feedback ?? 'N/A'})" : "Submitted: ${sub.submitDate.toString().split(' ')[0]}"),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.download_rounded, color: Colors.blue),
                                onPressed: () => _downloadAndOpenFile(sub),
                              ),
                              IconButton(
                                icon: const Icon(Icons.rate_review_outlined, color: Colors.orange),
                                onPressed: () => _showGradeDialog(sub), 
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}