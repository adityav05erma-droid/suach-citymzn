import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const MaterialApp(
      home: HomeScreen(),
      debugShowCheckedModeBanner: false,
    ));

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  File? _image;
  String _locationStatus = "लोकेशन लोड नहीं हुई है";
  Position? _position;
  String _selectedCategory = 'कचरा फैलाना';
  bool _isLoading = false;

  Future<void> _takePhoto() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera, imageQuality: 40);
    if (pickedFile != null) {
      setState(() => _image = File(pickedFile.path));
      _getGPSLocation();
    }
  }

  Future<void> _getGPSLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _locationStatus = "लोकेशन अनुमति हमेशा के लिए अस्वीकार कर दी गई है";
        });
        return;
      }
      Position pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _position = pos;
        _locationStatus = "Lat: ${pos.latitude.toStringAsFixed(4)}, Lng: ${pos.longitude.toStringAsFixed(4)}";
      });
    } catch (e) {
      setState(() {
        _locationStatus = "लोकेशन प्राप्त करने में त्रुटि: $e";
      });
    }
  }

  Future<void> _sendToServer() async {
    if (_image == null || _position == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("सफल रिपोर्टिंग के लिए फोटो और GPS लोकेशन जरूरी है!"),
        backgroundColor: Colors.redAccent,
      ));
      return;
    }
    setState(() => _isLoading = true);

    try {
      // NOTE: If testing on a physical android device, replace localhost with your development PC's IP address (e.g. 192.168.x.x)
      var request = http.MultipartRequest('POST', Uri.parse('http://localhost:5000/api/complaints'));
      request.fields['category'] = _selectedCategory;
      request.fields['latitude'] = _position!.latitude.toString();
      request.fields['longitude'] = _position!.longitude.toString();
      request.fields['timestamp'] = DateTime.now().toIso8601String();
      request.files.add(await http.MultipartFile.fromPath('photo', _image!.path));

      var response = await request.send();
      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("नगरपालिका को उल्लंघन की रिपोर्ट सफलतापूर्वक भेज दी गई है!"),
          backgroundColor: Colors.green,
        ));
        setState(() {
          _image = null;
          _position = null;
          _locationStatus = "लोकेशन लोड नहीं हुई है";
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("सर्वर कनेक्शन फेल!"),
          backgroundColor: Colors.orangeAccent,
        ));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("त्रुटि: $e"),
        backgroundColor: Colors.red,
      ));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          "स्वच्छ नगर ऐप (Citizen App)", 
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)
        ),
        backgroundColor: Colors.green[700],
        elevation: 2,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            GestureDetector(
              onTap: _takePhoto,
              child: Container(
                height: 250,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.grey[300]!, width: 2),
                ),
                child: _image == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.camera_alt, size: 60, color: Colors.green[600]),
                          const SizedBox(height: 10),
                          Text(
                            "उल्लंघन की फोटो खींचने के लिए यहाँ क्लिक करें",
                            style: TextStyle(color: Colors.grey[700], fontSize: 15, fontWeight: FontWeight.w500),
                          )
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.file(_image!, fit: BoxFit.cover),
                      ),
              ),
            ),
            const SizedBox(height: 25),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                labelText: "उल्लंघन का प्रकार",
                filled: true,
                fillColor: Colors.white,
              ),
              items: ['कचरा फैलाना', 'सार्वजनिक स्थान पर थूकना/पीक'].map((String val) {
                return DropdownMenuItem<String>(value: val, child: Text(val));
              }).toList(),
              onChanged: (value) => setState(() => _selectedCategory = value!),
            ),
            const SizedBox(height: 20),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: Colors.grey[200]!),
                borderRadius: BorderRadius.circular(10),
              ),
              child: ListTile(
                leading: const Icon(Icons.location_on, color: Colors.red, size: 28),
                title: Text(
                  _locationStatus,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                subtitle: const Text("GPS अक्षांश और देशांतर विवरण"),
                tileColor: Colors.grey[50],
              ),
            ),
            const SizedBox(height: 35),
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton.icon(
                    onPressed: _sendToServer,
                    icon: const Icon(Icons.send, color: Colors.white),
                    label: const Text(
                      "रिपोर्ट सबमिट करें",
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                    ),
                  )
          ],
        ),
      ),
    );
  }
}
