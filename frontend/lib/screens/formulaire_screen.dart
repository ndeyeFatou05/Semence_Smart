import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import '../providers/location_provider.dart';
import '../widgets/map_location_picker.dart';
import 'resultat_screen.dart';

// ============================================================
// ÉCRAN DU FORMULAIRE DE SAISIE DES CONDITIONS AGRICOLES
// Permet à l'agriculteur de saisir ses paramètres et
// d'obtenir une recommandation de semences adaptée
// ============================================================
class FormulaireScreen extends StatefulWidget {
  // Type de culture : "serre" ou "plein_air"
  final String type;
  // Nom de la culture : "Tomate", "Arachide", "Poivron"...
  final String culture;

  const FormulaireScreen({
    required this.type,
    required this.culture,
    Key? key,
  }) : super(key: key);

  @override
  _FormulaireScreenState createState() => _FormulaireScreenState();
}

class _FormulaireScreenState extends State<FormulaireScreen>
    with SingleTickerProviderStateMixin {

  // ============================================================
  // CLÉ DU FORMULAIRE — pour valider les champs obligatoires
  // ============================================================
  final _formKey = GlobalKey<FormState>();

  // ============================================================
  // VARIABLES DES PARAMÈTRES AGRICOLES
  // Ces valeurs sont modifiées par les sliders et dropdowns
  // ============================================================
  double _temperature = 28.0;   // Température en °C
  double _humidite = 60.0;      // Humidité en %
  double _eau = 30.0;           // Disponibilité en eau en mm
  String? _sol;                 // Type de sol sélectionné
  String? _zone;                // Zone géographique sélectionnée
  String? _saison;              // Saison de culture sélectionnée
  bool _loading = false;        // Indique si une requête est en cours

  // ============================================================
  // VARIABLES DE LOCALISATION GPS
  // Remplies automatiquement quand l'agriculteur choisit
  // sa position sur la carte OpenStreetMap
  // ============================================================
  bool _isLocationLoaded = false;  // Vrai si la position GPS est détectée
  LatLng? _positionGPS;            // Coordonnées GPS exactes
  String _adresseExacte = "";      // Nom du village/ville détecté
  String _zoneGPS = "";            // Zone agronomique selon GPS

  // ============================================================
  // ANIMATIONS — pour une interface fluide et agréable
  // ============================================================
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;      // Animation de fondu
  late Animation<Offset> _slideAnimation;     // Animation de glissement

  // ============================================================
  // LISTES DES OPTIONS DES DROPDOWNS
  // ============================================================
  // Types de sol disponibles au Sénégal
  final List<String> sols = ['Sableux', 'Limoneux', 'Argileux', 'Lateritique', 'Tourbeux'];

  // Zones géographiques du Sénégal
  final List<String> zones = [
    'Nord (Louga, Matam, Podor)',
    'Centre (Thiès, Diourbel, Kaolack)',
    'Sud (Ziguinchor, Sédhiou, Kolda)',
    'Vallée du Fleuve (Saint-Louis, Dagana)',
    'Littoral (Dakar, Mbour, Saly)'
  ];

  // Saisons agricoles au Sénégal
  final List<String> saisons = [
    'Hivernage (juin - septembre)',
    'Saison sèche (octobre - mai)',
    'Contre-saison (novembre - février)'
  ];

  // ============================================================
  // INITIALISATION — appelée une seule fois au démarrage
  // ============================================================
  @override
  void initState() {
    super.initState();

    // Initialisation des animations
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
        parent: _animationController, curve: Curves.easeIn);
    _slideAnimation = Tween<Offset>(
        begin: const Offset(0, 0.1), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _animationController, curve: Curves.easeOut));
    _animationController.forward();

    // Définir les valeurs par défaut selon le type de culture
    _setDefaultValues();
    // Charger la localisation de l'utilisateur
    _loadUserLocation();
  }

  // ============================================================
  // VALEURS PAR DÉFAUT SELON LE TYPE DE CULTURE
  // Serre : température et humidité plus élevées
  // Plein air : valeurs standard
  // ============================================================
  void _setDefaultValues() {
    setState(() {
      _saison = 'Hivernage (juin - septembre)';
      if (widget.type == "serre") {
        _temperature = 25.0;
        _humidite = 65.0;
      } else {
        _temperature = 28.0;
        _humidite = 60.0;
      }
    });
  }

  // ============================================================
  // CHARGEMENT DE LA LOCALISATION DEPUIS LE PROVIDER
  // Récupère la zone détectée automatiquement au démarrage
  // ============================================================
  void _loadUserLocation() {
    final locationProvider = Provider.of<LocationProvider>(
        context, listen: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        String detectedZone = locationProvider.currentZone;
        String formattedZone = _getFormattedZone(detectedZone);
        if (formattedZone.isNotEmpty) {
          _zone = formattedZone;
          _isLocationLoaded = true;
        }
      });
    });
  }

  // ============================================================
  // CONVERSION DU NOM DE ZONE EN FORMAT COMPLET (Provider)
  // Ex: "Nord" → "Nord (Louga, Matam, Podor)"
  // ============================================================
  String _getFormattedZone(String zone) {
    switch (zone) {
      case 'Nord': return 'Nord (Louga, Matam, Podor)';
      case 'Centre': return 'Centre (Thiès, Diourbel, Kaolack)';
      case 'Sud': return 'Sud (Ziguinchor, Sédhiou, Kolda)';
      case 'Littoral': return 'Littoral (Dakar, Mbour, Saly)';
      case 'Vallée': return 'Vallée du Fleuve (Saint-Louis, Dagana)';
      default: return '';
    }
  }

  // ============================================================
  // CONVERSION DE LA ZONE GPS EN FORMAT COMPLET
  // Utilisée quand l'agriculteur choisit sa position sur la carte
  // Ex: "Centre" → "Centre (Thiès, Diourbel, Kaolack)"
  // ============================================================
  String _getFormattedZoneFromGPS(String zone) {
    if (zone.contains('Nord')) return 'Nord (Louga, Matam, Podor)';
    if (zone.contains('Vallée')) return 'Vallée du Fleuve (Saint-Louis, Dagana)';
    if (zone.contains('Littoral') || zone.contains('Niayes'))
      return 'Littoral (Dakar, Mbour, Saly)';
    if (zone.contains('Centre')) return 'Centre (Thiès, Diourbel, Kaolack)';
    if (zone.contains('Casamance') || zone.contains('Sud'))
      return 'Sud (Ziguinchor, Sédhiou, Kolda)';
    return 'Centre (Thiès, Diourbel, Kaolack)';
  }

  // ============================================================
  // DÉTERMINATION AUTOMATIQUE DE LA SAISON SELON LA ZONE
  // La Casamance et le Sud ont une saison des pluies plus longue
  // Le Littoral favorise la contre-saison pour la tomate
  // ============================================================
  String _getSaisonFormattee(String zone) {
    if (zone.contains('Casamance') || zone.contains('Sud')) {
      return 'Hivernage (juin - septembre)';
    } else if (zone.contains('Littoral') || zone.contains('Niayes')) {
      return 'Contre-saison (novembre - février)';
    } else {
      return 'Hivernage (juin - septembre)';
    }
  }

  // ============================================================
  // PARAMÈTRES AUTOMATIQUES SELON LA ZONE GPS
  // Quand l'agriculteur choisit sa position sur la carte,
  // ces paramètres sont appliqués automatiquement aux sliders
  // Basés sur les données agronomiques du Sénégal
  // ============================================================
  Map<String, dynamic> _getAutoParams(String zone, double lat, double lng) {
    if (zone.contains('Nord') || zone.contains('Vallée')) {
      // Zone Nord/Fleuve : climat sec, sol sableux, peu d'eau
      return {
        'temperature': 32.0,
        'humidite': 45.0,
        'sol': 'Sableux',
        'saison': 'hivernage',
        'eau': 20.0
      };
    } else if (zone.contains('Littoral') || zone.contains('Niayes')) {
      // Zone Niayes/Littoral : microclimat frais, sol limoneux
      return {
        'temperature': 25.0,
        'humidite': 70.0,
        'sol': 'Limoneux',
        'saison': 'contre-saison',
        'eau': 40.0
      };
    } else if (zone.contains('Centre')) {
      // Zone Centre/Bassin arachidier : chaleur modérée, sol sableux
      return {
        'temperature': 30.0,
        'humidite': 55.0,
        'sol': 'Sableux',
        'saison': 'hivernage',
        'eau': 25.0
      };
    } else if (zone.contains('Sud') || zone.contains('Casamance')) {
      // Zone Sud/Casamance : climat humide, sol argileux
      return {
        'temperature': 28.0,
        'humidite': 75.0,
        'sol': 'Argileux',
        'saison': 'hivernage',
        'eau': 60.0
      };
    } else {
      // Valeurs par défaut si zone non reconnue
      return {
        'temperature': 28.0,
        'humidite': 60.0,
        'sol': 'Sableux',
        'saison': 'hivernage',
        'eau': 30.0
      };
    }
  }

  // ============================================================
  // SOUMISSION DU FORMULAIRE — Analyse détaillée
  // Envoie les données au backend et affiche les résultats
  // ============================================================
  Future<void> _submit() async {
    // Validation des champs du formulaire
    if (!_formKey.currentState!.validate()) return;
    if (_sol == null || _zone == null || _saison == null) {
      _showErrorSnackBar('Veuillez remplir tous les champs');
      return;
    }

    setState(() => _loading = true);

    try {
      // Simplification des valeurs pour l'API backend
      final zoneSimple = _zone!.split(' ')[0].replaceAll('(', '');
      final saisonSimple = _saison!.split(' ')[0].toLowerCase();

      // Appel à l'API backend pour obtenir la recommandation
      final result = await ApiService.analyseConditions(
        culture: widget.culture,
        typeCulture: widget.type,
        temperature: _temperature,
        humidite: _humidite,
        sol: _sol!,
        zone: zoneSimple,
        saison: saisonSimple,
        eau: _eau,
      );

      // Navigation vers l'écran de résultats
      if (result['success'] == true) {
        Navigator.push(context,
            MaterialPageRoute(
                builder: (_) => ResultatScreen(result: result['data'])));
      } else {
        _showErrorSnackBar(result['message'] ?? 'Erreur inconnue');
      }
    } catch (e) {
      _showErrorSnackBar('Erreur: ${e.toString()}');
    } finally {
      setState(() => _loading = false);
    }
  }

  // ============================================================
  // AFFICHAGE D'UN MESSAGE D'ERREUR EN BAS DE L'ÉCRAN
  // ============================================================
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red));
  }

  // ============================================================
  // NETTOYAGE DES RESSOURCES À LA FERMETURE DE L'ÉCRAN
  // ============================================================
  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // ============================================================
  // CONSTRUCTION DE L'INTERFACE PRINCIPALE
  // ============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(),
      // Affiche un écran de chargement pendant l'analyse
      body: _loading ? _buildLoadingScreen() : _buildForm(),
    );
  }

  // ============================================================
  // BARRE DE NAVIGATION EN HAUT DE L'ÉCRAN
  // Affiche le nom de la culture et le type de culture
  // ============================================================
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.culture,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          Text(
              widget.type == "serre"
                  ? "Culture sous serre"
                  : "Culture plein champ",
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.normal)),
        ],
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: Colors.green[800],
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: [Colors.green[50]!, Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
        ),
      ),
      actions: [
        IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () => _showHelpDialog())
      ],
    );
  }

  // ============================================================
  // ÉCRAN DE CHARGEMENT — affiché pendant l'analyse en cours
  // ============================================================
  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: [Colors.green[400]!, Colors.green[700]!]),
              shape: BoxShape.circle,
            ),
            child: const Center(
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 3)),
          ),
          const SizedBox(height: 24),
          Text("Analyse en cours...",
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700])),
          const SizedBox(height: 8),
          Text("Évaluation des conditions pour ${widget.culture}",
              style: TextStyle(fontSize: 14, color: Colors.grey[500])),
        ],
      ),
    );
  }

  // ============================================================
  // FORMULAIRE PRINCIPAL — contient tous les champs de saisie
  // ============================================================
  Widget _buildForm() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // En-tête avec nom de la culture
                _buildHeader(),
                const SizedBox(height: 24),

                // Carte OpenStreetMap pour choisir la position GPS
                _buildLocationCard(),
                const SizedBox(height: 24),

                // Sliders pour les conditions environnementales
                _buildSectionTitle("🌡️ Conditions environnementales"),
                const SizedBox(height: 16),
                _buildModernSlider(
                    label: "Température",
                    value: _temperature,
                    min: 15, max: 45, unit: "°C",
                    icon: Icons.thermostat,
                    color: Colors.orange,
                    onChanged: (val) =>
                        setState(() => _temperature = val)),
                _buildModernSlider(
                    label: "Humidité",
                    value: _humidite,
                    min: 20, max: 95, unit: "%",
                    icon: Icons.water_drop,
                    color: Colors.blue,
                    onChanged: (val) =>
                        setState(() => _humidite = val)),
                _buildModernSlider(
                    label: "Disponibilité en eau",
                    value: _eau,
                    min: 0, max: 100, unit: "mm",
                    icon: Icons.water,
                    color: Colors.cyan,
                    onChanged: (val) => setState(() => _eau = val)),

                const SizedBox(height: 24),

                // Dropdowns pour le sol et la saison
                _buildSectionTitle("🌍 Paramètres du sol"),
                const SizedBox(height: 16),
                _buildModernDropdown(
                    label: "Type de sol",
                    value: _sol,
                    items: sols,
                    icon: Icons.landscape,
                    onChanged: (val) => setState(() => _sol = val)),
                const SizedBox(height: 16),
                _buildModernDropdown(
                    label: "Saison de culture",
                    value: _saison,
                    items: saisons,
                    icon: Icons.calendar_today,
                    onChanged: (val) =>
                        setState(() => _saison = val)),

                const SizedBox(height: 32),

                // Bouton de soumission du formulaire
                _buildSubmitButton(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EN-TÊTE DU FORMULAIRE — bannière verte avec icône et titre
  // ============================================================
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [Colors.green[600]!, Colors.green[800]!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: Colors.green.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10))
        ],
      ),
      child: Row(
        children: [
          // Icône selon le type de culture
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16)),
            child: Icon(
                widget.type == "serre"
                    ? Icons.home_work
                    : Icons.agriculture,
                color: Colors.white,
                size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.culture,
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                    "Remplissez les informations ci-dessous pour obtenir une analyse personnalisée",
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.8))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CARTE DE LOCALISATION — carte OpenStreetMap interactive
  // Quand l'agriculteur clique sur sa position :
  // → Les coordonnées GPS sont enregistrées
  // → Le nom du village/ville est affiché
  // → Les paramètres (température, sol...) se remplissent auto
  // ============================================================
  Widget _buildLocationCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: MapLocationPicker(
            onLocationSelected: (LatLng position, String adresse,
                String zone) {
              // Récupération des paramètres automatiques selon la zone
              Map<String, dynamic> params =
                  _getAutoParams(zone, position.latitude, position.longitude);

              setState(() {
                // Enregistrement de la position GPS
                _positionGPS = position;
                _adresseExacte = adresse;
                _zoneGPS = zone;
                _isLocationLoaded = true;
                _zone = _getFormattedZoneFromGPS(zone);

                // Mise à jour automatique des sliders et dropdowns
                _temperature = params['temperature'];
                _humidite = params['humidite'];
                _eau = params['eau'];
                _sol = params['sol'];
                _saison = _getSaisonFormattee(zone);
              });
            },
          ),
        ),

        // Affichage de l'adresse et zone détectées sous la carte
        if (_isLocationLoaded)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(
                horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.landscape,
                    color: Colors.green[700], size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nom du village/ville détecté
                      Text(_adresseExacte,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[900])),
                      // Zone agronomique correspondante
                      Text("Zone agronomique : $_zoneGPS",
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.green[700])),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ============================================================
  // TITRE DE SECTION — texte en gras pour séparer les sections
  // ============================================================
  Widget _buildSectionTitle(String title) {
    return Text(title,
        style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800]));
  }

  // ============================================================
  // SLIDER MODERNE — pour régler les valeurs numériques
  // Affiche la valeur actuelle et les bornes min/max
  // ============================================================
  Widget _buildModernSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String unit,
    required IconData icon,
    required Color color,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(label,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[700])),
              const Spacer(),
              // Affichage de la valeur actuelle
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20)),
                child: Text("${value.toStringAsFixed(1)} $unit",
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
              value: value,
              min: min,
              max: max,
              activeColor: color,
              inactiveColor: color.withOpacity(0.2),
              divisions: (max - min).toInt(),
              label: value.toStringAsFixed(1),
              onChanged: onChanged),
          // Affichage des bornes min, milieu, max
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("$min $unit",
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey[400])),
              Text("${((min + max) / 2).toInt()} $unit",
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey[400])),
              Text("$max $unit",
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey[400])),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DROPDOWN MODERNE — pour choisir parmi une liste d'options
  // ============================================================
  Widget _buildModernDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
    bool isLocationAuto = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2))
        ],
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.green[600], size: 22),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none),
          filled: true,
          fillColor: Colors.grey[50],
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 12),
        ),
        items: items.map((item) {
          return DropdownMenuItem(
            value: item,
            child: Row(children: [
              if (isLocationAuto && value == item)
                Icon(Icons.location_on, color: Colors.green, size: 16),
              const SizedBox(width: 8),
              Text(item),
            ]),
          );
        }).toList(),
        onChanged: onChanged,
        validator: (v) => v == null ? 'Champ requis' : null,
        icon: Icon(Icons.arrow_drop_down, color: Colors.green[600]),
        dropdownColor: Colors.white,
        style: TextStyle(fontSize: 15, color: Colors.grey[800]),
      ),
    );
  }

  // ============================================================
  // BOUTON DE SOUMISSION — lance l'analyse détaillée
  // Envoie toutes les données au backend et navigue vers
  // l'écran des résultats avec la recommandation de semences
  // ============================================================
  Widget _buildSubmitButton() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [Colors.green[500]!, Colors.green[700]!]),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
              color: Colors.green.withOpacity(0.4),
              blurRadius: 15,
              offset: const Offset(0, 5))
        ],
      ),
      child: ElevatedButton(
        onPressed: _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.analytics, size: 22),
            SizedBox(width: 12),
            Text("Lancer l'analyse détaillée",
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // DIALOGUE D'AIDE — explique chaque paramètre à l'agriculteur
  // Accessible via le bouton "?" en haut à droite
  // ============================================================
  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: const Text("💡 Conseils",
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHelpItem("🌡️ Température",
                "Température moyenne journalière de votre région"),
            const SizedBox(height: 12),
            _buildHelpItem("💧 Humidité",
                "Taux d'humidité dans l'air (moyenne journalière)"),
            const SizedBox(height: 12),
            _buildHelpItem("🌍 Type de sol",
                "Nature dominante de votre sol (sableux, argileux, etc.)"),
            const SizedBox(height: 12),
            _buildHelpItem(
                "📍 Zone", "Votre zone géographique au Sénégal"),
            const SizedBox(height: 12),
            _buildHelpItem("💦 Eau",
                "Quantité d'eau disponible pour l'irrigation (mm/semaine)"),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Fermer"))
        ],
      ),
    );
  }

  // ============================================================
  // ÉLÉMENT D'AIDE — affiche un titre et une description
  // ============================================================
  Widget _buildHelpItem(String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("• ",
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style:
                      const TextStyle(fontWeight: FontWeight.bold)),
              Text(description,
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey[600])),
            ],
          ),
        ),
      ],
    );
  }
}