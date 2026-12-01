class land {
  bool? landmarkExist;
  List<Landmarks>? landmarks;
  Map<String, Landmarks>? landmarksMap; // Add this line
  Map<String, String>? landmarksNameMap; // Add this line
  List<String>? landmarkNames;


  land({this.landmarkExist, this.landmarks, this.landmarksMap,this.landmarkNames, this.landmarksNameMap}); // Update the constructor

  land.fromJson(dynamic json) {
    landmarkExist = json['landmarkExist'];
    if (json['landmarks'] != null) {
      landmarks = <Landmarks>[];
      landmarksMap = {}; // Initialize the map
      landmarkNames = [];
      landmarksNameMap = {};
      json['landmarks'].forEach((v) {
        Landmarks landmark = Landmarks.fromJson(v);
        landmarks!.add(landmark);
        landmarksMap![landmark.sId!] = landmark; // Add to the map using polyID as the key
        final polyId = landmark.properties?.polyId;
        if (polyId != null) {
          final existing = landmarksMap![polyId];
          if (existing == null) {
            landmarksMap![polyId] = landmark;
          } else {
            final siblings = existing.properties!.siblingLandmarks ??= [];
            if (!siblings.contains(landmark.sId)) {
              siblings.add(landmark.sId!);
            }
          }
        }

        final clientId = landmark.properties?.clientId;
        if(clientId != null){
          landmarksMap![clientId] = landmark;
        }

        if(landmark.name != null){
          landmarkNames!.add(landmark.name!);
          if(landmark.properties!.polyId != null){
            landmarksNameMap![landmark.name!] = landmark.properties!.polyId!;
          }
        }
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['landmarkExist'] = this.landmarkExist;
    if (this.landmarks != null) {
      data['landmarks'] = this.landmarks!.map((v) => v.toJson()).toList();
    }
    return data;
  }



  void mergeLandmarks(List<Landmarks>? landmarksList) {
    if (landmarksList != null) {
      landmarks ??= [];
      landmarks!.addAll(landmarksList);
      // Update landmarksMap and landmarksNameMap accordingly
      landmarksMap ??= {};
      landmarksNameMap ??= {};
      for (var landmark in landmarksList) {
        landmarksMap![landmark.sId!] = landmark; // Add to the map using polyID as the key
        if (landmark.properties!.polyId != null) {
          if(landmarksMap![landmark.properties!.polyId!] != null){
            landmarksMap![landmark.properties!.polyId!]?.properties?.siblingLandmarks ??= [];
            if(!landmarksMap![landmark.properties!.polyId!]!.properties!.siblingLandmarks!.contains(landmark.sId!)){
              landmarksMap![landmark.properties!.polyId!]!.properties!.siblingLandmarks!.add(landmark.sId!);
            }
          }else{
            landmarksMap![landmark.properties!.polyId!] = landmark; // Add to the map using polyID as the key
          }
        }
        if (landmark.name != null) {
          landmarkNames ??= [];
          landmarkNames!.add(landmark.name!);
          if (landmark.properties!.polyId != null) {
            landmarksNameMap![landmark.name!] = landmark.properties!.polyId!;
          }
        }
      }
      print("Himanshuchecker ${landmarksMap!.length}");
    }
  }
}


class Landmarks {
  Element? element;
  Properties? properties;
  String? sId;
  int? priority;
  String? buildingID;
  int? coordinateX;
  int? coordinateY;
  int? doorX;
  int? doorY;
  String? featureType;
  String? type;
  int? floor;
  String? geometryType;
  String? name;
  List<Lifts>? lifts;
  List<Stairs>? stairs;
  List<Escalator>? escalators;
  List<Ramps>? ramps;
  double? centerX;
  double? centerY;
  List<Others>? others;
  String? createdAt;
  String? updatedAt;
  int? iV;
  String? buildingName;
  String? venueName;
  bool? wasPolyIdNull;
  String? roadName;
  late renderDetails renderDetail;

  renderDetails populateRenderDetails(Map<dynamic,dynamic> landmarkRef){
      var name=landmarkRef["name"];
      var subType=landmarkRef["element"]?['subType'];
      var type=landmarkRef["element"]?['type'];
      var fileName = landmarkRef['properties']?['filename'];
      if(landmarkRef["properties"]["animalRef"] !=null && landmarkRef["properties"]["animalRef"].isNotEmpty){
        return renderDetails(landmarkRef["properties"]["animalRef"]?["render_name"]?["en"]??landmarkRef["properties"]?["animalRef"]?["common_name"]["en"]??name??subType??type??"", landmarkRef["properties"]?["animalRef"]?["icon"]??fileName??"", "#3AADE8",);
      }
      if(landmarkRef["properties"]["doctorRef"] != null && landmarkRef["properties"]["doctorRef"].isNotEmpty){
        return renderDetails(landmarkRef["properties"]?["doctorRef"]?["name"]??name??subType??type??"", landmarkRef["properties"]?["doctorRef"]?["icon"]??fileName??"", "#3AADE8",);
      }
      final exhibitorRef = landmarkRef["properties"]?["exhibitorRef"];
      if(exhibitorRef is Map && exhibitorRef.isNotEmpty){
        final organizationName = exhibitorRef["organizationDetails"]?["organizationName"]?.toString().trim();
        final companyLogo = exhibitorRef["brandingDetails"]?["companyLogo"]?.toString();
        return renderDetails((organizationName != null && organizationName.isNotEmpty)?organizationName:name??subType??type??"", (companyLogo != null && companyLogo.isNotEmpty)?companyLogo:fileName??"", "#3AADE8",);
      }
      final outletRef = landmarkRef["properties"]?["outletRef"];
      if (outletRef is Map && outletRef.isNotEmpty) {
        final outletName = outletRef["name"]?.toString().trim();
        final outletLogo = outletRef["logo"]?.toString();
        print("Debug Got OutlEt Ref $outletName $outletRef");
        return renderDetails(
          outletName != null && outletName.isNotEmpty ? outletName : name ?? subType ?? type ?? "",
          outletLogo != null && outletLogo.isNotEmpty ? outletLogo : fileName ?? "",
          "#3AADE8",
        );
      }
    return renderDetails(name??subType??type??"", fileName??"", "#3AADE8");
  }

  Landmarks(
      {this.element,
        this.properties,
        this.priority,
        this.sId,
        this.buildingID,
        this.coordinateX,
        this.coordinateY,
        this.doorX,
        this.doorY,
        this.featureType,
        this.type,
        this.floor,
        this.geometryType,
        this.name,
        this.lifts,
        this.stairs,
        this.ramps,
        this.centerX,
        this.centerY,
        this.escalators,
        this.others,
        this.createdAt,
        this.updatedAt,
        this.iV,
        this.buildingName,
        this.venueName,
        this.roadName,
        this.wasPolyIdNull});


  Landmarks.fromJson(dynamic json) {
    element =
    json['element'] != null ? new Element.fromJson(json['element']) : null;
    properties = json['properties'] != null
        ? new Properties.fromJson(json['properties'])
        : null;
    sId = json['_id'];
    wasPolyIdNull = false;
    if(properties != null) {
      if (properties!.polyId == null) {
        wasPolyIdNull = true;
        properties!.polyId = json['_id'];
      }
    }
    buildingID = json['building_ID'];
    coordinateX = json['coordinateX']!=null?json['coordinateX'].toInt():json['coordinateX'];
    coordinateY = json['coordinateY']!=null?json['coordinateY'].toInt():json['coordinateY'];
    doorX = json['doorX'] != null ? json['doorX'].toInt():json['doorX'];
    doorY = json['doorY']!=null? json['doorY'].toInt():json['doorY'];
    featureType = json['feature_type'];
    type = json['type'];
    floor = json['floor'];
    geometryType = json['geometryType'];
    name = json['name'];
    if(element != null) {
      if (name == null && element!.subType != null &&
          element!.type != "Floor" && element!.subType != "beacons") {
        name = element!.subType;
      }
    }
    if (json['lifts'] != null) {
      lifts = <Lifts>[];
      json['lifts'].forEach((v) {
        lifts!.add(new Lifts.fromJson(v));
      });
    }
    if (json['stairs'] != null) {
      stairs = <Stairs>[];
      json['stairs'].forEach((v) {
        stairs!.add(new Stairs.fromJson(v));
      });
    }
    if (json['escalators'] != null) {
      escalators = <Escalator>[];
      json['escalators'].forEach((v) {
        escalators!.add(new Escalator.fromJson(v));
      });
    }
    if (json['ramps'] != null) {
      ramps = <Ramps>[];
      json['ramps'].forEach((v) {
        ramps!.add(new Ramps.fromJson(v));
      });
    }
    centerX= json['centerX']!=null?json['centerX']+0.0:json['centerX'];
    centerY= json['centerY']!=null?json['centerY']+0.0:json['centerY'];
    if (json['others'] != null) {
      others = <Others>[];
      json['others'].forEach((v) {
        others!.add(new Others.fromJson(v));
      });
    }
    createdAt = json['createdAt'];
    updatedAt = json['updatedAt'];
    iV = json['__v'];
    priority = json['priority'];
    buildingName = json['buildingName'];
    roadName = json['roadName'];
    venueName = json['venueName'];
    renderDetail= populateRenderDetails(json);
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    if (this.element != null) {
      data['element'] = this.element!.toJson();
    }
    if (this.properties != null) {
      data['properties'] = this.properties!.toJson();
    }
    data['_id'] = this.sId;
    data['building_ID'] = this.buildingID;
    data['coordinateX'] = this.coordinateX;
    data['coordinateY'] = this.coordinateY;
    data['doorX'] = this.doorX;
    data['doorY'] = this.doorY;
    data['feature_type'] = this.featureType;
    data['type'] = this.type;
    data['floor'] = this.floor;
    data['geometryType'] = this.geometryType;
    data['name'] = this.name;
    if (this.lifts != null) {
      data['lifts'] = this.lifts!.map((v) => v.toJson()).toList();
    }
    if (this.escalators != null) {
      data['escalators'] = this.escalators!.map((v) => v.toJson()).toList();
    }
    if (this.ramps != null) {
      data['ramps'] = this.ramps!.map((v) => v.toJson()).toList();
    }
    data['centerX']=this.centerX;
    data['centerY']=this.centerY;
    if (this.stairs != null) {
      data['stairs'] = this.stairs!.map((v) => v.toJson()).toList();
    }
    if (this.others != null) {
      data['others'] = this.others!.map((v) => v.toJson()).toList();
    }
    data['createdAt'] = this.createdAt;
    data['updatedAt'] = this.updatedAt;
    data['__v'] = this.iV;
    data['priority'] = this.priority;
    data['buildingName'] = this.buildingName;
    data['venueName'] = this.venueName;
    return data;
  }
}


class Element {
  String? type;
  String? subType;

  Element({this.type, this.subType});

  Element.fromJson(Map<dynamic, dynamic> json) {
    type = json['type'];
    subType = json['subType'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['type'] = this.type;
    data['subType'] = this.subType;
    return data;
  }
}

class Properties {
  bool? hideElement;
  String? contactNo;
  String? daysOpen;
  String? direction;
  List<String>? keywords;
  String? doorMaterial;
  List<dynamic>? centroid;
  String? doorType;
  String? email;
  String? endTime;
  String? latitude;
  String? doorLat;
  String? longitude;
  String? doorLng;
  String? motion;
  String? node;
  String? nodeId;
  String? openingMechanism;
  String? protocol;
  String? startTime;
  String? timings;
  String? url;
  String? macId;
  String? arName;
  String? arValue;
  String? approxHeight;
  String? tapDirection;
  String? tapType;
  String? basinClock;
  bool? blowDryer;
  String? cubicleClock;
  bool? handShower;
  bool? liquidSoap;
  String? numCubicles;
  String? numUrinals;
  String? numWashbasin;
  String? description;
  bool? paperNapkins;
  bool? sanitaryNapkins;
  bool? soapbar;
  bool? tapMug;
  bool? toiletRolls;
  String? urinalClock;
  String? washroomType;
  String? wheelChairAccessibility;
  String? downwardSteps;
  String? name;
  String? stepHeight;
  String? stepsNumber;
  String? upwardSteps;
  String? stairsPoint;
  String? audio;
  String? brailleAvailability;
  String? capacity;
  String? callLocation;
  String? panelDir;
  bool isWaypoint = false;
  String? shopNature;
  String? alertName;
  String? photo;
  bool? polygonExist;
  String? polyId;
  String? filename;
  List<String>? nonWalkableGrids;
  int? floorLength;
  int? floorBreadth;
  List<String>? flrDistMatrix;
  List<String>? frConn;
  List<String>? clickedPoints;
  int? floorAngle;
  String? doorNumber;
  List<String>? polygonId;
  List<Media>? media;
  List<String>? jumperBeacons;
  List<String>? connectedJumpers;
  List<String>? siblingLandmarks;
  String? jumperInstruction;
  String? color;
  Map<String,dynamic>? animalRef;
  Map<String,dynamic>? doctorRef;
  Map<String,dynamic>? stopRef;
  Map<String,dynamic>? poiRef;
  Map<String,dynamic>? galleryRef;
  Map<String,dynamic>? exhibitorRef;
  Map<String,dynamic>? outletRef;
  List<Map<String,dynamic>>? eventSessionRef;
  String? logo;
  String? groupName;
  String? clientId;

  Properties(
      {this.contactNo,
        this.daysOpen,
        this.direction,
        this.keywords,
        this.doorMaterial,
        this.doorType,
        this.email,
        this.endTime,
        this.centroid,
        this.latitude,
        this.longitude,
        this.doorLat,
        this.doorLng,
        this.motion,
        this.node,
        this.nodeId,
        this.openingMechanism,
        this.protocol,
        this.startTime,
        this.timings,
        this.url,
        this.macId,
        this.arName,
        this.arValue,
        this.approxHeight,
        this.tapDirection,
        this.tapType,
        this.basinClock,
        this.blowDryer,
        this.cubicleClock,
        this.handShower,
        this.liquidSoap,
        this.numCubicles,
        this.numUrinals,
        this.numWashbasin,
        this.paperNapkins,
        this.sanitaryNapkins,
        this.soapbar,
        this.tapMug,
        this.toiletRolls,
        this.urinalClock,
        this.washroomType,
        this.description,
        this.wheelChairAccessibility,
        this.downwardSteps,
        this.name,
        this.stepHeight,
        this.stepsNumber,
        this.upwardSteps,
        this.stairsPoint,
        this.audio,
        this.brailleAvailability,
        this.capacity,
        this.callLocation,
        this.panelDir,
        this.shopNature,
        this.alertName,
        this.photo,
        this.polygonExist,
        this.polyId,
        this.filename,
        this.nonWalkableGrids,
        this.floorLength,
        this.floorBreadth,
        this.flrDistMatrix,
        this.frConn,
        this.clickedPoints,
        this.floorAngle,
        this.doorNumber,
        this.polygonId,
      this.media,
        this.siblingLandmarks,
        this.jumperBeacons,this.connectedJumpers,this.jumperInstruction,this.color,this.animalRef, this.doctorRef, this.stopRef,this.poiRef,this.galleryRef,this.exhibitorRef,this.outletRef,this.eventSessionRef,this.logo, this.clientId});

  Properties.fromJson(Map<dynamic, dynamic> json) {
    hideElement = json['hideElement'] is bool ? json['hideElement'] : json['hideElement']?.toString() == 'true';
    contactNo = json['contactNo'];
    daysOpen = json['daysOpen'];
    direction = json['direction'];
    keywords = json['keywords'];
    doorMaterial = json['doorMaterial'];
    doorType = json['doorType'];
    centroid = json['centroid'];
    email = json['email'];
    endTime = json['endTime'];
    latitude = json['latitude'];
    longitude = json['longitude'];
    doorLat = json['doorLat']??json['doorLatitude'];
    doorLng = json['doorLng']??json['doorLongitude'];
    motion = json['motion'];
    node = json['node'];
    nodeId = json['nodeId'];
    openingMechanism = json['openingMechanism'];
    protocol = json['protocol'];
    startTime = json['startTime'];
    timings = json['timings'];
    url = json['url'];
    macId = json['macId'];
    arName = json['arName'];
    description = json['description'];
    arValue = json['arValue'];
    approxHeight = json['approxHeight'];
    tapDirection = json['tapDirection'];
    tapType = json['tapType'];
    basinClock = json['basinClock'];
    blowDryer = json['blowDryer'];
    cubicleClock = json['cubicleClock'];
    handShower = json['handShower'];
    liquidSoap = json['liquidSoap'];
    numCubicles = json['numCubicles'];
    numUrinals = json['numUrinals'];
    numWashbasin = json['numWashbasin'];
    paperNapkins = json['paperNapkins'];
    sanitaryNapkins = json['sanitaryNapkins'];
    soapbar = json['soapbar'];
    tapMug = json['tapMug'];
    toiletRolls = json['toiletRolls'];
    urinalClock = json['urinalClock'];
    washroomType = json['washroomType'];
    wheelChairAccessibility = json['wheelChairAccessibility'];
    downwardSteps = json['downwardSteps'];
    name = json['name'];
    stepHeight = json['stepHeight'];
    stepsNumber = json['stepsNumber'];
    upwardSteps = json['upwardSteps'];
    stairsPoint = json['stairsPoint'];
    audio = json['audio'];
    brailleAvailability = json['brailleAvailability'];
    capacity = json['capacity'];
    callLocation = json['callLocation'];
    panelDir = json['panelDir'];
    shopNature = json['shopNature'];
    alertName = json['alertName'];
    photo = json['photo'];
    polygonExist = json['polygonExist'];
    polyId = json['polyId'];
    filename = json['filename'];
    nonWalkableGrids = json['nonWalkableGrids']?.cast<String>();
    floorLength = json['floorLength'];
    floorBreadth = json['floorBreadth'];
    flrDistMatrix = json['flr_dist_matrix']?.cast<String>();
    frConn = json['frConn']?.cast<String>();
    clickedPoints = json['clickedPoints']?.cast<String>();
    floorAngle = json['floorAngle'];
    doorNumber = json['doorNumber'];
    polygonId = json['polygonId']?.cast<String>();
    media = (json['media'] as List<dynamic>?)
        ?.map((v) => Media.fromJson(v))
        .toList();
    jumperBeacons = json['jumperBeacons']?.cast<String>();
    connectedJumpers = json['connectedJumpers']?.cast<String>();
    jumperInstruction = json['jumperInstruction'];
    color = json['color'];
    siblingLandmarks = json['siblingLandmarks']?.cast<String>();
    animalRef=json['animalRef'];
    doctorRef=json['doctorRef'];
    stopRef=json['stopRef'];
    poiRef=json['poiRef'];
    galleryRef=json['galleryRef'];
    exhibitorRef=json['exhibitorRef'] is Map?Map<String,dynamic>.from(json['exhibitorRef']):null;
    outletRef=json['outletRef'] is Map?Map<String,dynamic>.from(json['outletRef']):null;
    eventSessionRef=json['eventSessionRef'] is List?(json['eventSessionRef'] as List).whereType<Map>().map((v) => Map<String,dynamic>.from(v)).toList():null;
    logo=json['logo'];
    groupName = json['groupName'];
    clientId = json['clientId'];
  }



  Map<dynamic, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['hideElement'] = this.hideElement;
    data['contactNo'] = this.contactNo;
    data['daysOpen'] = this.daysOpen;
    data['keywords'] = this.keywords;
    data['direction'] = this.direction;
    data['doorMaterial'] = this.doorMaterial;
    data['doorType'] = this.doorType;
    data['email'] = this.email;
    data['endTime'] = this.endTime;
    data['centroid'] = this.centroid;
    data['latitude'] = this.latitude;
    data['longitude'] = this.longitude;
    data['doorLat'] = this.doorLat;
    data['doorLng'] = this.doorLng;
    data['motion'] = this.motion;
    data['node'] = this.node;
    data['nodeId'] = this.nodeId;
    data['openingMechanism'] = this.openingMechanism;
    data['protocol'] = this.protocol;
    data['startTime'] = this.startTime;
    data['timings'] = this.timings;
    data['url'] = this.url;
    data['macId'] = this.macId;
    data['arName'] = this.arName;
    data['arValue'] = this.arValue;
    data['description'] = this.description;
    data['approxHeight'] = this.approxHeight;
    data['tapDirection'] = this.tapDirection;
    data['tapType'] = this.tapType;
    data['basinClock'] = this.basinClock;
    data['blowDryer'] = this.blowDryer;
    data['cubicleClock'] = this.cubicleClock;
    data['handShower'] = this.handShower;
    data['liquidSoap'] = this.liquidSoap;
    data['numCubicles'] = this.numCubicles;
    data['numUrinals'] = this.numUrinals;
    data['numWashbasin'] = this.numWashbasin;
    data['paperNapkins'] = this.paperNapkins;
    data['sanitaryNapkins'] = this.sanitaryNapkins;
    data['soapbar'] = this.soapbar;
    data['tapMug'] = this.tapMug;
    data['toiletRolls'] = this.toiletRolls;
    data['urinalClock'] = this.urinalClock;
    data['washroomType'] = this.washroomType;
    data['wheelChairAccessibility'] = this.wheelChairAccessibility;
    data['downwardSteps'] = this.downwardSteps;
    data['name'] = this.name;
    data['stepHeight'] = this.stepHeight;
    data['stepsNumber'] = this.stepsNumber;
    data['upwardSteps'] = this.upwardSteps;
    data['stairsPoint'] = this.stairsPoint;
    data['audio'] = this.audio;
    data['brailleAvailability'] = this.brailleAvailability;
    data['capacity'] = this.capacity;
    data['callLocation'] = this.callLocation;
    data['panelDir'] = this.panelDir;
    data['shopNature'] = this.shopNature;
    data['alertName'] = this.alertName;
    data['photo'] = this.photo;
    data['polygonExist'] = this.polygonExist;
    data['polyId'] = this.polyId;
    data['filename'] = this.filename;
    data['nonWalkableGrids'] = this.nonWalkableGrids;
    data['floorLength'] = this.floorLength;
    data['floorBreadth'] = this.floorBreadth;
    data['flr_dist_matrix'] = this.flrDistMatrix;
    data['frConn'] = this.frConn;
    data['clickedPoints'] = this.clickedPoints;
    data['floorAngle'] = this.floorAngle;
    data['doorNumber'] = this.doorNumber;
    data['polygonId'] = this.polygonId;
    data['color'] = this.color;
    if (this.media != null) {
      data['media'] = this.media!.map((v) => v.toJson()).toList();
    }
    data['jumperBeacons']=this.jumperBeacons;
    data['connectedJumpers']=this.connectedJumpers;
    data['jumperInstruction']=this.jumperInstruction;
    data['animalRef']=this.animalRef;
    data['doctorRef']=this.doctorRef;
    data['stopRef']=this.stopRef;
    data['poiRef']=this.poiRef;
    data['siblingLandmarks']=this.siblingLandmarks;
    data['galleryRef']=this.galleryRef;
    data['exhibitorRef']=this.exhibitorRef;
    data['outletRef']=this.outletRef;
    data['eventSessionRef']=this.eventSessionRef;
    data['logo']=this.logo;
    data['groupName'] = this.groupName;
    data['clientId'] = this.clientId;
    return data;
  }
}

class Lifts {
  String? name;
  int? distance;
  int? x;
  int? y;
  double? lat;
  double? lng;

  Lifts({this.name, this.distance, this.x, this.y});

  Lifts.fromJson(Map<dynamic, dynamic> json) {
    name = json['name'];
    try {
      distance = json['distance'];
    }catch(e){
      print('name $name');
    }
    x = json['x'].toInt();
    y = json['y'].toInt();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    data['lat'] = this.lat;
    data['lng'] = this.lng;
    return data;
  }
}

class Jumper {
  String? name;
  int? distance;
  int? x;
  int? y;
  double? lat;
  double? lng;
  String? msg;
  List<String>? releasingJumperId;
  List<String>? beacons;
  List<Jumper>? releasingJumperObject;
  Jumper({this.name, this.distance, this.x, this.y,this.lat,this.lng,this.msg,this.releasingJumperId,this.beacons,this.releasingJumperObject});


  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    data['lat'] = this.lat;
    data['lng'] = this.lng;
    data['msg']=this.msg;
    data['releasingJumperId']=this.releasingJumperId;
    data['beacons']=this.beacons;
    return data;
  }
}


class CommonConnection {
  String? name;
  int? d1;
  int? d2;
  int? x1;
  int? x2;
  int? y1;
  int? y2;

  CommonConnection({this.name, this.x1, this.y1,this.x2,this.y2,this.d1, this.d2});

}
class CommonStairs {
  String? name;
  int? distance;
  int? x1;
  int? x2;
  int? y1;
  int? y2;

  CommonStairs({this.name, this.distance, this.x1, this.y1, this.x2, this.y2});
}

class CommonRamp {
  String? name;
  int? distance;
  int? x1;
  int? x2;
  int? y1;
  int? y2;

  CommonRamp({this.name, this.distance, this.x1, this.y1, this.x2, this.y2});
}
class Stairs {
  String? name;
  int? distance;
  int? x;
  int? y;

  Stairs({this.name, this.distance, this.x, this.y});

  Stairs.fromJson(Map<dynamic, dynamic> json) {
    name = json['name'];
    distance = json['distance'];
    x = json['x'].toInt();
    y = json['y'].toInt();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    return data;
  }
}

class Escalator {
  String? name;
  int? distance;
  int? x;
  int? y;

  Escalator({this.name, this.distance, this.x, this.y});

  Escalator.fromJson(Map<dynamic, dynamic> json) {
    name = json['name'];
    distance = json['distance'];
    x = json['x'].toInt();
    y = json['y'].toInt();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    return data;
  }
}

class Ramps {
  String? name;
  int? distance;
  int? x;
  int? y;

  Ramps({this.name, this.distance, this.x, this.y});

  Ramps.fromJson(Map<dynamic, dynamic> json) {
    name = json['name'];
    distance = json['distance'];
    x = json['x'].toInt();
    y = json['y'].toInt();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    return data;
  }
}

class Others {
  String? name;
  int? distance;
  int? x;
  int? y;

  Others({this.name, this.distance, this.x, this.y});

  Others.fromJson(Map<dynamic, dynamic> json) {
    name = json['name'];
    distance = json['distance'];
    x = json['x'].toInt();
    y = json['y'].toInt();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['name'] = this.name;
    data['distance'] = this.distance;
    data['x'] = this.x;
    data['y'] = this.y;
    return data;
  }
}

class Media {
  String? originalname;
  String? mimetype;
  int? size;
  String? sId;

  Media({this.originalname, this.mimetype, this.size, this.sId});

  Media.fromJson(Map<dynamic, dynamic> json) {
    originalname = json['originalname'];
    mimetype = json['mimetype'];
    size = json['size'];
    sId = json['_id'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['originalname'] = this.originalname;
    data['mimetype'] = this.mimetype;
    data['size'] = this.size;
    data['_id'] = this.sId;
    return data;
  }
}

class renderDetails{
  String name;
  String logo;
  String color;

  renderDetails(this.name, this.logo, this.color);


  @override
  String toString() {
    return 'renderDetails{name: $name, logo: $logo color: $color}';
  }
}
