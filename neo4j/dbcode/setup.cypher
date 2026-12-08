// ============================================================
// Electoral System - Neo4j Graph Schema
// Language: English
// Neo4j 5.x / Cypher
// ============================================================
// ------------------------------------------------------------
// 1. Uniqueness constraints
// ------------------------------------------------------------

CREATE CONSTRAINT institution_id_unique IF NOT EXISTS
FOR (n:Institution) REQUIRE n.institutionId IS UNIQUE;

CREATE CONSTRAINT election_process_id_unique IF NOT EXISTS
FOR (n:ElectionProcess) REQUIRE n.processId IS UNIQUE;

CREATE CONSTRAINT municipality_id_unique IF NOT EXISTS
FOR (n:Municipality) REQUIRE n.municipalityId IS UNIQUE;

CREATE CONSTRAINT province_id_unique IF NOT EXISTS
FOR (n:Province) REQUIRE n.provinceId IS UNIQUE;

CREATE CONSTRAINT person_id_unique IF NOT EXISTS
FOR (n:Person) REQUIRE n.personId IS UNIQUE;

CREATE CONSTRAINT electoral_section_id_unique IF NOT EXISTS
FOR (n:ElectoralSection) REQUIRE n.sectionId IS UNIQUE;

CREATE CONSTRAINT polling_station_id_unique IF NOT EXISTS
FOR (n:PollingStation) REQUIRE n.stationId IS UNIQUE;

// ------------------------------------------------------------
// 2. Create Nodes And Relations on a Top-Down approach
// ------------------------------------------------------------

// 2.1. INSTITUTION
MERGE (institution:Institution { institutionId: 'I001' })
  SET institution.name = 'Spain',
      institution.type = 'Government';

// 2.2. ELECTION PROCESS
MERGE (election:ElectionProcess { processId: 'GE-2026-29N' })
  SET election.name     = '29N General Elections',
      election.type     = 'General Elections',
      election.date     = date('2026-11-29'),
      election.dateCall = date('2026-10-05'),
      election.status   = 'SCHEDULED';

// Connect institution and election
MATCH (institution:Institution { institutionId: 'I001' })
MATCH (election:ElectionProcess { processId: 'GE-2026-29N' })
MERGE (institution)-[:ORGANIZES]->(election);

// 2.3. PROVINCES
UNWIND [
  { provinceId: '01', name: 'Araba/Álava' },
  { provinceId: '02', name: 'Albacete' },
  { provinceId: '03', name: 'Alicante/Alacant' },
  { provinceId: '04', name: 'Almería' },
  { provinceId: '05', name: 'Ávila' },
  { provinceId: '06', name: 'Badajoz' },
  { provinceId: '07', name: 'Balears, Illes' },
  { provinceId: '08', name: 'Barcelona' },
  { provinceId: '09', name: 'Burgos' },
  { provinceId: '10', name: 'Cáceres' },
  { provinceId: '11', name: 'Cádiz' },
  { provinceId: '12', name: 'Castellón/Castelló' },
  { provinceId: '13', name: 'Ciudad Real' },
  { provinceId: '14', name: 'Córdoba' },
  { provinceId: '15', name: 'Coruña, A' },
  { provinceId: '16', name: 'Cuenca' },
  { provinceId: '17', name: 'Girona' },
  { provinceId: '18', name: 'Granada' },
  { provinceId: '19', name: 'Guadalajara' },
  { provinceId: '20', name: 'Gipuzkoa' },
  { provinceId: '21', name: 'Huelva' },
  { provinceId: '22', name: 'Huesca' },
  { provinceId: '23', name: 'Jaén' },
  { provinceId: '24', name: 'León' },
  { provinceId: '25', name: 'Lleida' },
  { provinceId: '26', name: 'La Rioja' },
  { provinceId: '27', name: 'Lugo' },
  { provinceId: '28', name: 'Madrid' },
  { provinceId: '29', name: 'Málaga' },
  { provinceId: '30', name: 'Murcia' },
  { provinceId: '31', name: 'Navarra' },
  { provinceId: '32', name: 'Ourense' },
  { provinceId: '33', name: 'Asturias' },
  { provinceId: '34', name: 'Palencia' },
  { provinceId: '35', name: 'Las Palmas' },
  { provinceId: '36', name: 'Pontevedra' },
  { provinceId: '37', name: 'Salamanca' },
  { provinceId: '38', name: 'Santa Cruz de Tenerife' },
  { provinceId: '39', name: 'Cantabria' },
  { provinceId: '40', name: 'Segovia' },
  { provinceId: '41', name: 'Sevilla' },
  { provinceId: '42', name: 'Soria' },
  { provinceId: '43', name: 'Tarragona' },
  { provinceId: '44', name: 'Teruel' },
  { provinceId: '45', name: 'Toledo' },
  { provinceId: '46', name: 'Valencia/València' },
  { provinceId: '47', name: 'Valladolid' },
  { provinceId: '48', name: 'Bizkaia' },
  { provinceId: '49', name: 'Zamora' },
  { provinceId: '50', name: 'Zaragoza' },
  // Autonomous cities
  { provinceId: '51', name: 'Ceuta' },
  { provinceId: '52', name: 'Melilla' }
] AS provinceData
MERGE (p:Province { provinceId: provinceData.provinceId })
  SET p.name = provinceData.name;
  
// 2.4. MUNICIPALITIES
// Municipalities (10 Top populated per Province)
UNWIND [
  {
    municipalityId: '01059',
    name: 'Vitoria-Gasteiz',
    population: 260699
  },
  {
    municipalityId: '01036',
    name: 'Laudio/Llodio',
    population: 18077
  },
  {
    municipalityId: '01002',
    name: 'Amurrio',
    population: 10364
  },
  {
    municipalityId: '01051',
    name: 'Agurain/Salvatierra',
    population: 5189
  },
  {
    municipalityId: '01901',
    name: 'Iruña Oka/Iruña de Oca',
    population: 3704
  },
  {
    municipalityId: '01043',
    name: 'Oyón-Oion',
    population: 3476
  },
  {
    municipalityId: '01001',
    name: 'Alegría-Dulantzi',
    population: 2955
  },
  {
    municipalityId: '01010',
    name: 'Ayala/Aiara',
    population: 2921
  },
  {
    municipalityId: '01063',
    name: 'Zuia',
    population: 2350
  },
  {
    municipalityId: '01058',
    name: 'Legutio',
    population: 2094
  },
  {
    municipalityId: '02003',
    name: 'Albacete',
    population: 175400
  },
  {
    municipalityId: '02037',
    name: 'Hellín',
    population: 30836
  },
  {
    municipalityId: '02081',
    name: 'Villarrobledo',
    population: 25400
  },
  {
    municipalityId: '02009',
    name: 'Almansa',
    population: 24615
  },
  {
    municipalityId: '02069',
    name: 'Roda, La',
    population: 15643
  },
  {
    municipalityId: '02025',
    name: 'Caudete',
    population: 10439
  },
  {
    municipalityId: '02074',
    name: 'Tobarra',
    population: 8006
  },
  {
    municipalityId: '02073',
    name: 'Tarazona de la Mancha',
    population: 6100
  },
  {
    municipalityId: '02045',
    name: 'Madrigueras',
    population: 4670
  },
  {
    municipalityId: '02024',
    name: 'Casas-Ibáñez',
    population: 4616
  },
  {
    municipalityId: '03014',
    name: 'Alacant/Alicante',
    population: 366221
  },
  {
    municipalityId: '03065',
    name: 'Elx/Elche',
    population: 245557
  },
  {
    municipalityId: '03133',
    name: 'Torrevieja',
    population: 98533
  },
  {
    municipalityId: '03099',
    name: 'Orihuela',
    population: 84560
  },
  {
    municipalityId: '03031',
    name: 'Benidorm',
    population: 77327
  },
  {
    municipalityId: '03009',
    name: 'Alcoi/Alcoy',
    population: 61468
  },
  {
    municipalityId: '03122',
    name: 'Sant Vicent del Raspeig/San Vicente del Raspeig',
    population: 60247
  },
  {
    municipalityId: '03066',
    name: 'Elda',
    population: 55222
  },
  {
    municipalityId: '03063',
    name: 'Dénia',
    population: 47261
  },
  {
    municipalityId: '03121',
    name: 'Santa Pola',
    population: 39709
  },
  {
    municipalityId: '04013',
    name: 'Almería',
    population: 205468
  },
  {
    municipalityId: '04079',
    name: 'Roquetas de Mar',
    population: 111240
  },
  {
    municipalityId: '04902',
    name: 'Ejido, El',
    population: 91440
  },
  {
    municipalityId: '04066',
    name: 'Níjar',
    population: 33319
  },
  {
    municipalityId: '04102',
    name: 'Vícar',
    population: 29342
  },
  {
    municipalityId: '04003',
    name: 'Adra',
    population: 25501
  },
  {
    municipalityId: '04053',
    name: 'Huércal-Overa',
    population: 20860
  },
  {
    municipalityId: '04100',
    name: 'Vera',
    population: 20282
  },
  {
    municipalityId: '04052',
    name: 'Huércal de Almería',
    population: 18660
  },
  {
    municipalityId: '04035',
    name: 'Cuevas del Almanzora',
    population: 15526
  },
  {
    municipalityId: '05019',
    name: 'Ávila',
    population: 59107
  },
  {
    municipalityId: '05016',
    name: 'Arévalo',
    population: 7851
  },
  {
    municipalityId: '05014',
    name: 'Arenas de San Pedro',
    population: 6460
  },
  {
    municipalityId: '05168',
    name: 'Navas del Marqués, Las',
    population: 5670
  },
  {
    municipalityId: '05240',
    name: 'Sotillo de la Adrada',
    population: 5081
  },
  {
    municipalityId: '05047',
    name: 'Candeleda',
    population: 5003
  },
  {
    municipalityId: '05241',
    name: 'Tiemblo, El',
    population: 4582
  },
  {
    municipalityId: '05057',
    name: 'Cebreros',
    population: 3345
  },
  {
    municipalityId: '05002',
    name: 'Adrada, La',
    population: 2853
  },
  {
    municipalityId: '05021',
    name: 'Barco de Ávila, El',
    population: 2308
  },
  {
    municipalityId: '06015',
    name: 'Badajoz',
    population: 150209
  },
  {
    municipalityId: '06083',
    name: 'Mérida',
    population: 60225
  },
  {
    municipalityId: '06044',
    name: 'Don Benito',
    population: 37986
  },
  {
    municipalityId: '06011',
    name: 'Almendralejo',
    population: 34587
  },
  {
    municipalityId: '06153',
    name: 'Villanueva de la Serena',
    population: 25773
  },
  {
    municipalityId: '06158',
    name: 'Zafra',
    population: 16735
  },
  {
    municipalityId: '06088',
    name: 'Montijo',
    population: 15198
  },
  {
    municipalityId: '06149',
    name: 'Villafranca de los Barros',
    population: 12284
  },
  {
    municipalityId: '06095',
    name: 'Olivenza',
    population: 11789
  },
  {
    municipalityId: '06070',
    name: 'Jerez de los Caballeros',
    population: 9095
  },
  {
    municipalityId: '07040',
    name: 'Palma',
    population: 434786
  },
  {
    municipalityId: '07026',
    name: 'Eivissa',
    population: 55337
  },
  {
    municipalityId: '07011',
    name: 'Calvià',
    population: 53793
  },
  {
    municipalityId: '07033',
    name: 'Manacor',
    population: 49153
  },
  {
    municipalityId: '07054',
    name: 'Santa Eulària des Riu',
    population: 42479
  },
  {
    municipalityId: '07031',
    name: 'Llucmajor',
    population: 40502
  },
  {
    municipalityId: '07036',
    name: 'Marratxí',
    population: 40422
  },
  {
    municipalityId: '07027',
    name: 'Inca',
    population: 36262
  },
  {
    municipalityId: '07015',
    name: 'Ciutadella de Menorca',
    population: 32431
  },
  {
    municipalityId: '07032',
    name: 'Maó',
    population: 30666
  },
  {
    municipalityId: '08019',
    name: 'Barcelona',
    population: 1731649
  },
  {
    municipalityId: '08101',
    name: 'Hospitalet de Llobregat, L\'',
    population: 289510
  },
  {
    municipalityId: '08279',
    name: 'Terrassa',
    population: 233270
  },
  {
    municipalityId: '08015',
    name: 'Badalona',
    population: 231542
  },
  {
    municipalityId: '08187',
    name: 'Sabadell',
    population: 225368
  },
  {
    municipalityId: '08121',
    name: 'Mataró',
    population: 131683
  },
  {
    municipalityId: '08245',
    name: 'Santa Coloma de Gramenet',
    population: 123981
  },
  {
    municipalityId: '08205',
    name: 'Sant Cugat del Vallès',
    population: 97983
  },
  {
    municipalityId: '08073',
    name: 'Cornellà de Llobregat',
    population: 92237
  },
  {
    municipalityId: '08200',
    name: 'Sant Boi de Llobregat',
    population: 85610
  },
  {
    municipalityId: '09059',
    name: 'Burgos',
    population: 177402
  },
  {
    municipalityId: '09219',
    name: 'Miranda de Ebro',
    population: 36622
  },
  {
    municipalityId: '09018',
    name: 'Aranda de Duero',
    population: 33956
  },
  {
    municipalityId: '09056',
    name: 'Briviesca',
    population: 6728
  },
  {
    municipalityId: '09209',
    name: 'Medina de Pomar',
    population: 6190
  },
  {
    municipalityId: '09410',
    name: 'Valle de Mena',
    population: 4155
  },
  {
    municipalityId: '09903',
    name: 'Villarcayo de Merindad de Castilla la Vieja',
    population: 4103
  },
  {
    municipalityId: '09194',
    name: 'Lerma',
    population: 2629
  },
  {
    municipalityId: '09321',
    name: 'Roa',
    population: 2276
  },
  {
    municipalityId: '09907',
    name: 'Alfoz de Quintanadueñas',
    population: 2158
  },
  {
    municipalityId: '10037',
    name: 'Cáceres',
    population: 96651
  },
  {
    municipalityId: '10148',
    name: 'Plasencia',
    population: 40132
  },
  {
    municipalityId: '10131',
    name: 'Navalmoral de la Mata',
    population: 17352
  },
  {
    municipalityId: '10067',
    name: 'Coria',
    population: 12001
  },
  {
    municipalityId: '10121',
    name: 'Miajadas',
    population: 9396
  },
  {
    municipalityId: '10195',
    name: 'Trujillo',
    population: 8611
  },
  {
    municipalityId: '10180',
    name: 'Talayuela',
    population: 7439
  },
  {
    municipalityId: '10104',
    name: 'Jaraíz de la Vera',
    population: 6831
  },
  {
    municipalityId: '10128',
    name: 'Moraleja',
    population: 6562
  },
  {
    municipalityId: '10127',
    name: 'Montehermoso',
    population: 5552
  },
  {
    municipalityId: '11020',
    name: 'Jerez de la Frontera',
    population: 213634
  },
  {
    municipalityId: '11004',
    name: 'Algeciras',
    population: 126589
  },
  {
    municipalityId: '11012',
    name: 'Cádiz',
    population: 109950
  },
  {
    municipalityId: '11031',
    name: 'San Fernando',
    population: 93338
  },
  {
    municipalityId: '11015',
    name: 'Chiclana de la Frontera',
    population: 90864
  },
  {
    municipalityId: '11027',
    name: 'Puerto de Santa María, El',
    population: 89983
  },
  {
    municipalityId: '11032',
    name: 'Sanlúcar de Barrameda',
    population: 70012
  },
  {
    municipalityId: '11022',
    name: 'Línea de la Concepción, La',
    population: 64499
  },
  {
    municipalityId: '11028',
    name: 'Puerto Real',
    population: 42527
  },
  {
    municipalityId: '11033',
    name: 'San Roque',
    population: 34310
  },
  {
    municipalityId: '12040',
    name: 'Castelló de la Plana/Castellón de la Plana',
    population: 183711
  },
  {
    municipalityId: '12135',
    name: 'Vila-real',
    population: 53623
  },
  {
    municipalityId: '12032',
    name: 'Borriana/Burriana',
    population: 37915
  },
  {
    municipalityId: '12126',
    name: 'Vall d\'Uixó, la',
    population: 32242
  },
  {
    municipalityId: '12138',
    name: 'Vinaròs',
    population: 30529
  },
  {
    municipalityId: '12027',
    name: 'Benicarló',
    population: 30296
  },
  {
    municipalityId: '12009',
    name: 'Almassora',
    population: 29159
  },
  {
    municipalityId: '12084',
    name: 'Onda',
    population: 26190
  },
  {
    municipalityId: '12028',
    name: 'Benicàssim/Benicasim',
    population: 20539
  },
  {
    municipalityId: '12082',
    name: 'Nules',
    population: 14315
  },
  {
    municipalityId: '13034',
    name: 'Ciudad Real',
    population: 76217
  },
  {
    municipalityId: '13071',
    name: 'Puertollano',
    population: 45565
  },
  {
    municipalityId: '13082',
    name: 'Tomelloso',
    population: 37060
  },
  {
    municipalityId: '13005',
    name: 'Alcázar de San Juan',
    population: 31914
  },
  {
    municipalityId: '13087',
    name: 'Valdepeñas',
    population: 30782
  },
  {
    municipalityId: '13053',
    name: 'Manzanares',
    population: 17728
  },
  {
    municipalityId: '13039',
    name: 'Daimiel',
    population: 17722
  },
  {
    municipalityId: '13056',
    name: 'Miguelturra',
    population: 15924
  },
  {
    municipalityId: '13079',
    name: 'Solana, La',
    population: 15242
  },
  {
    municipalityId: '13028',
    name: 'Campo de Criptana',
    population: 12868
  },
  {
    municipalityId: '14021',
    name: 'Córdoba',
    population: 323262
  },
  {
    municipalityId: '14038',
    name: 'Lucena',
    population: 43408
  },
  {
    municipalityId: '14056',
    name: 'Puente Genil',
    population: 29963
  },
  {
    municipalityId: '14042',
    name: 'Montilla',
    population: 22305
  },
  {
    municipalityId: '14055',
    name: 'Priego de Córdoba',
    population: 21764
  },
  {
    municipalityId: '14049',
    name: 'Palma del Río',
    population: 20438
  },
  {
    municipalityId: '14013',
    name: 'Cabra',
    population: 19995
  },
  {
    municipalityId: '14007',
    name: 'Baena',
    population: 18386
  },
  {
    municipalityId: '14054',
    name: 'Pozoblanco',
    population: 16931
  },
  {
    municipalityId: '14017',
    name: 'Carlota, La',
    population: 14503
  },
  {
    municipalityId: '15030',
    name: 'Coruña, A',
    population: 251543
  },
  {
    municipalityId: '15078',
    name: 'Santiago de Compostela',
    population: 100965
  },
  {
    municipalityId: '15036',
    name: 'Ferrol',
    population: 64367
  },
  {
    municipalityId: '15054',
    name: 'Narón',
    population: 39953
  },
  {
    municipalityId: '15058',
    name: 'Oleiros',
    population: 38793
  },
  {
    municipalityId: '15005',
    name: 'Arteixo',
    population: 34403
  },
  {
    municipalityId: '15002',
    name: 'Ames',
    population: 33276
  },
  {
    municipalityId: '15019',
    name: 'Carballo',
    population: 32120
  },
  {
    municipalityId: '15031',
    name: 'Culleredo',
    population: 31254
  },
  {
    municipalityId: '15073',
    name: 'Ribeira',
    population: 27102
  },
  {
    municipalityId: '16078',
    name: 'Cuenca',
    population: 53600
  },
  {
    municipalityId: '16203',
    name: 'Tarancón',
    population: 16748
  },
  {
    municipalityId: '16175',
    name: 'Quintanar del Rey',
    population: 7508
  },
  {
    municipalityId: '16190',
    name: 'San Clemente',
    population: 6797
  },
  {
    municipalityId: '16134',
    name: 'Motilla del Palancar',
    population: 6432
  },
  {
    municipalityId: '16154',
    name: 'Pedroñeras, Las',
    population: 6416
  },
  {
    municipalityId: '16133',
    name: 'Mota del Cuervo',
    population: 6089
  },
  {
    municipalityId: '16113',
    name: 'Iniesta',
    population: 4567
  },
  {
    municipalityId: '16106',
    name: 'Horcajo de Santiago',
    population: 3894
  },
  {
    municipalityId: '16066',
    name: 'Casasimarro',
    population: 3177
  },
  {
    municipalityId: '17079',
    name: 'Girona',
    population: 108666
  },
  {
    municipalityId: '17066',
    name: 'Figueres',
    population: 49689
  },
  {
    municipalityId: '17095',
    name: 'Lloret de Mar',
    population: 43000
  },
  {
    municipalityId: '17023',
    name: 'Blanes',
    population: 42699
  },
  {
    municipalityId: '17114',
    name: 'Olot',
    population: 39519
  },
  {
    municipalityId: '17155',
    name: 'Salt',
    population: 34491
  },
  {
    municipalityId: '17117',
    name: 'Palafrugell',
    population: 24543
  },
  {
    municipalityId: '17160',
    name: 'Sant Feliu de Guíxols',
    population: 23141
  },
  {
    municipalityId: '17015',
    name: 'Banyoles',
    population: 20865
  },
  {
    municipalityId: '17152',
    name: 'Roses',
    population: 20365
  },
  {
    municipalityId: '18087',
    name: 'Granada',
    population: 233975
  },
  {
    municipalityId: '18140',
    name: 'Motril',
    population: 59862
  },
  {
    municipalityId: '18017',
    name: 'Almuñécar',
    population: 27544
  },
  {
    municipalityId: '18021',
    name: 'Armilla',
    population: 25300
  },
  {
    municipalityId: '18905',
    name: 'Gabias, Las',
    population: 23584
  },
  {
    municipalityId: '18127',
    name: 'Maracena',
    population: 22294
  },
  {
    municipalityId: '18122',
    name: 'Loja',
    population: 20951
  },
  {
    municipalityId: '18022',
    name: 'Atarfe',
    population: 20914
  },
  {
    municipalityId: '18023',
    name: 'Baza',
    population: 20587
  },
  {
    municipalityId: '18193',
    name: 'Zubia, La',
    population: 20389
  },
  {
    municipalityId: '19130',
    name: 'Guadalajara',
    population: 92834
  },
  {
    municipalityId: '19046',
    name: 'Azuqueca de Henares',
    population: 35924
  },
  {
    municipalityId: '19024',
    name: 'Alovera',
    population: 14526
  },
  {
    municipalityId: '19071',
    name: 'Casar, El',
    population: 13962
  },
  {
    municipalityId: '19058',
    name: 'Cabanillas del Campo',
    population: 11572
  },
  {
    municipalityId: '19171',
    name: 'Marchamalo',
    population: 8714
  },
  {
    municipalityId: '19319',
    name: 'Villanueva de la Torre',
    population: 6666
  },
  {
    municipalityId: '19280',
    name: 'Torrejón del Rey',
    population: 6435
  },
  {
    municipalityId: '19326',
    name: 'Yebes',
    population: 5637
  },
  {
    municipalityId: '19220',
    name: 'Pioz',
    population: 5261
  },
  {
    municipalityId: '20069',
    name: 'Donostia/San Sebastián',
    population: 189866
  },
  {
    municipalityId: '20045',
    name: 'Irun',
    population: 63835
  },
  {
    municipalityId: '20067',
    name: 'Errenteria',
    population: 39363
  },
  {
    municipalityId: '20030',
    name: 'Eibar',
    population: 27484
  },
  {
    municipalityId: '20079',
    name: 'Zarautz',
    population: 23496
  },
  {
    municipalityId: '20055',
    name: 'Arrasate/Mondragón',
    population: 22450
  },
  {
    municipalityId: '20040',
    name: 'Hernani',
    population: 20375
  },
  {
    municipalityId: '20071',
    name: 'Tolosa',
    population: 20070
  },
  {
    municipalityId: '20902',
    name: 'Lasarte-Oria',
    population: 19435
  },
  {
    municipalityId: '20036',
    name: 'Hondarribia',
    population: 16788
  },
  {
    municipalityId: '21041',
    name: 'Huelva',
    population: 143215
  },
  {
    municipalityId: '21044',
    name: 'Lepe',
    population: 29677
  },
  {
    municipalityId: '21005',
    name: 'Almonte',
    population: 24864
  },
  {
    municipalityId: '21050',
    name: 'Moguer',
    population: 24083
  },
  {
    municipalityId: '21002',
    name: 'Aljaraque',
    population: 22737
  },
  {
    municipalityId: '21010',
    name: 'Ayamonte',
    population: 22001
  },
  {
    municipalityId: '21042',
    name: 'Isla Cristina',
    population: 21525
  },
  {
    municipalityId: '21021',
    name: 'Cartaya',
    population: 21471
  },
  {
    municipalityId: '21060',
    name: 'Punta Umbría',
    population: 16281
  },
  {
    municipalityId: '21013',
    name: 'Bollullos Par del Condado',
    population: 14314
  },
  {
    municipalityId: '22125',
    name: 'Huesca',
    population: 55454
  },
  {
    municipalityId: '22158',
    name: 'Monzón',
    population: 18525
  },
  {
    municipalityId: '22048',
    name: 'Barbastro',
    population: 17807
  },
  {
    municipalityId: '22112',
    name: 'Fraga',
    population: 15576
  },
  {
    municipalityId: '22130',
    name: 'Jaca',
    population: 14024
  },
  {
    municipalityId: '22061',
    name: 'Binéfar',
    population: 10235
  },
  {
    municipalityId: '22199',
    name: 'Sabiñánigo',
    population: 9695
  },
  {
    municipalityId: '22213',
    name: 'Sariñena',
    population: 4113
  },
  {
    municipalityId: '22225',
    name: 'Tamarite de Litera',
    population: 3464
  },
  {
    municipalityId: '22117',
    name: 'Graus',
    population: 3400
  },
  {
    municipalityId: '23050',
    name: 'Jaén',
    population: 112235
  },
  {
    municipalityId: '23055',
    name: 'Linares',
    population: 55633
  },
  {
    municipalityId: '23005',
    name: 'Andújar',
    population: 35610
  },
  {
    municipalityId: '23092',
    name: 'Úbeda',
    population: 33588
  },
  {
    municipalityId: '23060',
    name: 'Martos',
    population: 24462
  },
  {
    municipalityId: '23002',
    name: 'Alcalá la Real',
    population: 21496
  },
  {
    municipalityId: '23010',
    name: 'Bailén',
    population: 17119
  },
  {
    municipalityId: '23009',
    name: 'Baeza',
    population: 15575
  },
  {
    municipalityId: '23024',
    name: 'Carolina, La',
    population: 14677
  },
  {
    municipalityId: '23086',
    name: 'Torredelcampo',
    population: 13888
  },
  {
    municipalityId: '24089',
    name: 'León',
    population: 123446
  },
  {
    municipalityId: '24115',
    name: 'Ponferrada',
    population: 63186
  },
  {
    municipalityId: '24142',
    name: 'San Andrés del Rabanedo',
    population: 29944
  },
  {
    municipalityId: '24222',
    name: 'Villaquilambre',
    population: 18905
  },
  {
    municipalityId: '24008',
    name: 'Astorga',
    population: 10305
  },
  {
    municipalityId: '24010',
    name: 'Bañeza, La',
    population: 10195
  },
  {
    municipalityId: '24014',
    name: 'Bembibre',
    population: 8041
  },
  {
    municipalityId: '24189',
    name: 'Valverde de la Virgen',
    population: 7936
  },
  {
    municipalityId: '24202',
    name: 'Villablino',
    population: 7585
  },
  {
    municipalityId: '24163',
    name: 'Sariegos',
    population: 5456
  },
  {
    municipalityId: '25120',
    name: 'Lleida',
    population: 146266
  },
  {
    municipalityId: '25217',
    name: 'Tàrrega',
    population: 19057
  },
  {
    municipalityId: '25040',
    name: 'Balaguer',
    population: 17729
  },
  {
    municipalityId: '25137',
    name: 'Mollerussa',
    population: 15763
  },
  {
    municipalityId: '25203',
    name: 'Seu d\'Urgell, La',
    population: 13009
  },
  {
    municipalityId: '25011',
    name: 'Alcarràs',
    population: 10256
  },
  {
    municipalityId: '25207',
    name: 'Solsona',
    population: 9717
  },
  {
    municipalityId: '25072',
    name: 'Cervera',
    population: 9603
  },
  {
    municipalityId: '25110',
    name: 'Guissona',
    population: 7774
  },
  {
    municipalityId: '25019',
    name: 'Almacelles',
    population: 7018
  },
  {
    municipalityId: '26089',
    name: 'Logroño',
    population: 152150
  },
  {
    municipalityId: '26036',
    name: 'Calahorra',
    population: 25367
  },
  {
    municipalityId: '26018',
    name: 'Arnedo',
    population: 15140
  },
  {
    municipalityId: '26071',
    name: 'Haro',
    population: 12167
  },
  {
    municipalityId: '26084',
    name: 'Lardero',
    population: 12060
  },
  {
    municipalityId: '26011',
    name: 'Alfaro',
    population: 9923
  },
  {
    municipalityId: '26168',
    name: 'Villamediana de Iregua',
    population: 9263
  },
  {
    municipalityId: '26102',
    name: 'Nájera',
    population: 8336
  },
  {
    municipalityId: '26138',
    name: 'Santo Domingo de la Calzada',
    population: 6441
  },
  {
    municipalityId: '26021',
    name: 'Autol',
    population: 4958
  },
  {
    municipalityId: '27028',
    name: 'Lugo',
    population: 100143
  },
  {
    municipalityId: '27031',
    name: 'Monforte de Lemos',
    population: 18933
  },
  {
    municipalityId: '27066',
    name: 'Viveiro',
    population: 15120
  },
  {
    municipalityId: '27065',
    name: 'Vilalba',
    population: 13852
  },
  {
    municipalityId: '27057',
    name: 'Sarria',
    population: 13726
  },
  {
    municipalityId: '27019',
    name: 'Foz',
    population: 10329
  },
  {
    municipalityId: '27051',
    name: 'Ribadeo',
    population: 10022
  },
  {
    municipalityId: '27902',
    name: 'Burela',
    population: 9630
  },
  {
    municipalityId: '27016',
    name: 'Chantada',
    population: 8171
  },
  {
    municipalityId: '27039',
    name: 'Outeiro de Rei',
    population: 5420
  },
  {
    municipalityId: '28079',
    name: 'Madrid',
    population: 3506730
  },
  {
    municipalityId: '28092',
    name: 'Móstoles',
    population: 214817
  },
  {
    municipalityId: '28005',
    name: 'Alcalá de Henares',
    population: 203208
  },
  {
    municipalityId: '28074',
    name: 'Leganés',
    population: 195734
  },
  {
    municipalityId: '28065',
    name: 'Getafe',
    population: 193238
  },
  {
    municipalityId: '28058',
    name: 'Fuenlabrada',
    population: 190076
  },
  {
    municipalityId: '28007',
    name: 'Alcorcón',
    population: 175719
  },
  {
    municipalityId: '28148',
    name: 'Torrejón de Ardoz',
    population: 143526
  },
  {
    municipalityId: '28106',
    name: 'Parla',
    population: 137471
  },
  {
    municipalityId: '28006',
    name: 'Alcobendas',
    population: 123342
  },
  {
    municipalityId: '29067',
    name: 'Málaga',
    population: 599063
  },
  {
    municipalityId: '29069',
    name: 'Marbella',
    population: 159786
  },
  {
    municipalityId: '29070',
    name: 'Mijas',
    population: 95104
  },
  {
    municipalityId: '29094',
    name: 'Vélez-Málaga',
    population: 86048
  },
  {
    municipalityId: '29054',
    name: 'Fuengirola',
    population: 85211
  },
  {
    municipalityId: '29051',
    name: 'Estepona',
    population: 79621
  },
  {
    municipalityId: '29025',
    name: 'Benalmádena',
    population: 78338
  },
  {
    municipalityId: '29901',
    name: 'Torremolinos',
    population: 71329
  },
  {
    municipalityId: '29082',
    name: 'Rincón de la Victoria',
    population: 52454
  },
  {
    municipalityId: '29007',
    name: 'Alhaurín de la Torre',
    population: 45066
  },
  {
    municipalityId: '30030',
    name: 'Murcia',
    population: 479405
  },
  {
    municipalityId: '30016',
    name: 'Cartagena',
    population: 220704
  },
  {
    municipalityId: '30024',
    name: 'Lorca',
    population: 98969
  },
  {
    municipalityId: '30027',
    name: 'Molina de Segura',
    population: 78458
  },
  {
    municipalityId: '30005',
    name: 'Alcantarilla',
    population: 43876
  },
  {
    municipalityId: '30037',
    name: 'Torre-Pacheco',
    population: 41479
  },
  {
    municipalityId: '30003',
    name: 'Águilas',
    population: 37811
  },
  {
    municipalityId: '30035',
    name: 'San Javier',
    population: 36524
  },
  {
    municipalityId: '30043',
    name: 'Yecla',
    population: 36453
  },
  {
    municipalityId: '30019',
    name: 'Cieza',
    population: 35577
  },
  {
    municipalityId: '31201',
    name: 'Pamplona/Iruña',
    population: 209094
  },
  {
    municipalityId: '31232',
    name: 'Tudela',
    population: 38903
  },
  {
    municipalityId: '31086',
    name: 'Valle de Egüés/Eguesibar',
    population: 22825
  },
  {
    municipalityId: '31060',
    name: 'Burlada/Burlata',
    population: 21280
  },
  {
    municipalityId: '31901',
    name: 'Barañáin/Barañain',
    population: 19642
  },
  {
    municipalityId: '31907',
    name: 'Zizur Mayor/Zizur Nagusia',
    population: 16510
  },
  {
    municipalityId: '31097',
    name: 'Estella-Lizarra',
    population: 14317
  },
  {
    municipalityId: '31023',
    name: 'Aranguren',
    population: 13216
  },
  {
    municipalityId: '31903',
    name: 'Berriozar',
    population: 11361
  },
  {
    municipalityId: '31227',
    name: 'Tafalla',
    population: 10854
  },
  {
    municipalityId: '32054',
    name: 'Ourense',
    population: 105769
  },
  {
    municipalityId: '32019',
    name: 'Carballiño, O',
    population: 14249
  },
  {
    municipalityId: '32085',
    name: 'Verín',
    population: 13956
  },
  {
    municipalityId: '32009',
    name: 'Barco de Valdeorras, O',
    population: 13368
  },
  {
    municipalityId: '32008',
    name: 'Barbadás',
    population: 11201
  },
  {
    municipalityId: '32032',
    name: 'Xinzo de Limia',
    population: 9699
  },
  {
    municipalityId: '32058',
    name: 'Pereiro de Aguiar, O',
    population: 6794
  },
  {
    municipalityId: '32001',
    name: 'Allariz',
    population: 6497
  },
  {
    municipalityId: '32075',
    name: 'San Cibrao das Viñas',
    population: 5751
  },
  {
    municipalityId: '32024',
    name: 'Celanova',
    population: 5723
  },
  {
    municipalityId: '33024',
    name: 'Gijón',
    population: 269894
  },
  {
    municipalityId: '33044',
    name: 'Oviedo',
    population: 223968
  },
  {
    municipalityId: '33004',
    name: 'Avilés',
    population: 75517
  },
  {
    municipalityId: '33066',
    name: 'Siero',
    population: 53049
  },
  {
    municipalityId: '33031',
    name: 'Langreo',
    population: 38612
  },
  {
    municipalityId: '33037',
    name: 'Mieres',
    population: 36373
  },
  {
    municipalityId: '33016',
    name: 'Castrillón',
    population: 21998
  },
  {
    municipalityId: '33020',
    name: 'Corvera de Asturias',
    population: 15785
  },
  {
    municipalityId: '33060',
    name: 'San Martín del Rey Aurelio',
    population: 15531
  },
  {
    municipalityId: '33076',
    name: 'Villaviciosa',
    population: 15379
  },
  {
    municipalityId: '34120',
    name: 'Palencia',
    population: 77466
  },
  {
    municipalityId: '34004',
    name: 'Aguilar de Campoo',
    population: 6916
  },
  {
    municipalityId: '34225',
    name: 'Villamuriel de Cerrato',
    population: 6501
  },
  {
    municipalityId: '34023',
    name: 'Venta de Baños',
    population: 6372
  },
  {
    municipalityId: '34080',
    name: 'Guardo',
    population: 5502
  },
  {
    municipalityId: '34157',
    name: 'Saldaña',
    population: 2844
  },
  {
    municipalityId: '34079',
    name: 'Grijota',
    population: 2839
  },
  {
    municipalityId: '34069',
    name: 'Dueñas',
    population: 2605
  },
  {
    municipalityId: '34056',
    name: 'Cervera de Pisuerga',
    population: 2272
  },
  {
    municipalityId: '34047',
    name: 'Carrión de los Condes',
    population: 1997
  },
  {
    municipalityId: '35016',
    name: 'Palmas de Gran Canaria, Las',
    population: 381868
  },
  {
    municipalityId: '35026',
    name: 'Telde',
    population: 104168
  },
  {
    municipalityId: '35022',
    name: 'Santa Lucía de Tirajana',
    population: 78584
  },
  {
    municipalityId: '35004',
    name: 'Arrecife',
    population: 70811
  },
  {
    municipalityId: '35019',
    name: 'San Bartolomé de Tirajana',
    population: 54291
  },
  {
    municipalityId: '35017',
    name: 'Puerto del Rosario',
    population: 46150
  },
  {
    municipalityId: '35006',
    name: 'Arucas',
    population: 39232
  },
  {
    municipalityId: '35002',
    name: 'Agüimes',
    population: 33800
  },
  {
    municipalityId: '35011',
    name: 'Ingenio',
    population: 32905
  },
  {
    municipalityId: '35014',
    name: 'Oliva, La',
    population: 30022
  },
  {
    municipalityId: '36057',
    name: 'Vigo',
    population: 294489
  },
  {
    municipalityId: '36038',
    name: 'Pontevedra',
    population: 83316
  },
  {
    municipalityId: '36060',
    name: 'Vilagarcía de Arousa',
    population: 37888
  },
  {
    municipalityId: '36045',
    name: 'Redondela',
    population: 28874
  },
  {
    municipalityId: '36008',
    name: 'Cangas',
    population: 26711
  },
  {
    municipalityId: '36026',
    name: 'Marín',
    population: 23991
  },
  {
    municipalityId: '36042',
    name: 'Ponteareas',
    population: 23211
  },
  {
    municipalityId: '36039',
    name: 'Porriño, O',
    population: 20965
  },
  {
    municipalityId: '36024',
    name: 'Lalín',
    population: 20292
  },
  {
    municipalityId: '36017',
    name: 'Estrada, A',
    population: 20112
  },
  {
    municipalityId: '37274',
    name: 'Salamanca',
    population: 146110
  },
  {
    municipalityId: '37294',
    name: 'Santa Marta de Tormes',
    population: 14976
  },
  {
    municipalityId: '37046',
    name: 'Béjar',
    population: 11993
  },
  {
    municipalityId: '37107',
    name: 'Ciudad Rodrigo',
    population: 11750
  },
  {
    municipalityId: '37085',
    name: 'Carbajosa de la Sagrada',
    population: 7791
  },
  {
    municipalityId: '37354',
    name: 'Villamayor',
    population: 7728
  },
  {
    municipalityId: '37362',
    name: 'Villares de la Reina',
    population: 6784
  },
  {
    municipalityId: '37246',
    name: 'Peñaranda de Bracamonte',
    population: 6162
  },
  {
    municipalityId: '37156',
    name: 'Guijuelo',
    population: 5427
  },
  {
    municipalityId: '37008',
    name: 'Alba de Tormes',
    population: 5099
  },
  {
    municipalityId: '38038',
    name: 'Santa Cruz de Tenerife',
    population: 211957
  },
  {
    municipalityId: '38023',
    name: 'San Cristóbal de La Laguna',
    population: 161108
  },
  {
    municipalityId: '38006',
    name: 'Arona',
    population: 87793
  },
  {
    municipalityId: '38017',
    name: 'Granadilla de Abona',
    population: 58752
  },
  {
    municipalityId: '38001',
    name: 'Adeje',
    population: 50021
  },
  {
    municipalityId: '38026',
    name: 'Orotava, La',
    population: 42514
  },
  {
    municipalityId: '38031',
    name: 'Realejos, Los',
    population: 37867
  },
  {
    municipalityId: '38028',
    name: 'Puerto de la Cruz',
    population: 31137
  },
  {
    municipalityId: '38011',
    name: 'Candelaria',
    population: 29023
  },
  {
    municipalityId: '38043',
    name: 'Tacoronte',
    population: 24619
  },
  {
    municipalityId: '39075',
    name: 'Santander',
    population: 175425
  },
  {
    municipalityId: '39087',
    name: 'Torrelavega',
    population: 51796
  },
  {
    municipalityId: '39020',
    name: 'Castro-Urdiales',
    population: 33450
  },
  {
    municipalityId: '39016',
    name: 'Camargo',
    population: 30577
  },
  {
    municipalityId: '39052',
    name: 'Piélagos',
    population: 26901
  },
  {
    municipalityId: '39008',
    name: 'Astillero, El',
    population: 18448
  },
  {
    municipalityId: '39073',
    name: 'Santa Cruz de Bezana',
    population: 13904
  },
  {
    municipalityId: '39025',
    name: 'Corrales de Buelna, Los',
    population: 10958
  },
  {
    municipalityId: '39079',
    name: 'Santoña',
    population: 10835
  },
  {
    municipalityId: '39035',
    name: 'Laredo',
    population: 10698
  },
  {
    municipalityId: '40194',
    name: 'Segovia',
    population: 52375
  },
  {
    municipalityId: '40076',
    name: 'Espinar, El',
    population: 10409
  },
  {
    municipalityId: '40063',
    name: 'Cuéllar',
    population: 9527
  },
  {
    municipalityId: '40155',
    name: 'Palazuelos de Eresma',
    population: 6107
  },
  {
    municipalityId: '40181',
    name: 'Real Sitio de San Ildefonso',
    population: 5217
  },
  {
    municipalityId: '40112',
    name: 'Lastrilla, La',
    population: 4781
  },
  {
    municipalityId: '40040',
    name: 'Cantalejo',
    population: 3619
  },
  {
    municipalityId: '40906',
    name: 'San Cristóbal de Segovia',
    population: 3161
  },
  {
    municipalityId: '40138',
    name: 'Nava de la Asunción',
    population: 2806
  },
  {
    municipalityId: '40043',
    name: 'Carbonero el Mayor',
    population: 2463
  },
  {
    municipalityId: '41091',
    name: 'Sevilla',
    population: 689423
  },
  {
    municipalityId: '41038',
    name: 'Dos Hermanas',
    population: 142519
  },
  {
    municipalityId: '41004',
    name: 'Alcalá de Guadaíra',
    population: 77474
  },
  {
    municipalityId: '41095',
    name: 'Utrera',
    population: 52403
  },
  {
    municipalityId: '41059',
    name: 'Mairena del Aljarafe',
    population: 48017
  },
  {
    municipalityId: '41081',
    name: 'Rinconada, La',
    population: 40724
  },
  {
    municipalityId: '41039',
    name: 'Écija',
    population: 39659
  },
  {
    municipalityId: '41069',
    name: 'Palacios y Villafranca, Los',
    population: 38761
  },
  {
    municipalityId: '41034',
    name: 'Coria del Río',
    population: 31278
  },
  {
    municipalityId: '41024',
    name: 'Carmona',
    population: 30240
  },
  {
    municipalityId: '42173',
    name: 'Soria',
    population: 41025
  },
  {
    municipalityId: '42020',
    name: 'Almazán',
    population: 5544
  },
  {
    municipalityId: '42043',
    name: 'Burgo de Osma-Ciudad de Osma',
    population: 5283
  },
  {
    municipalityId: '42134',
    name: 'Ólvega',
    population: 3782
  },
  {
    municipalityId: '42004',
    name: 'Ágreda',
    population: 3133
  },
  {
    municipalityId: '42095',
    name: 'Golmayo',
    population: 3085
  },
  {
    municipalityId: '42162',
    name: 'San Esteban de Gormaz',
    population: 2962
  },
  {
    municipalityId: '42164',
    name: 'San Leonardo de Yagüe',
    population: 1954
  },
  {
    municipalityId: '42069',
    name: 'Covaleda',
    population: 1560
  },
  {
    municipalityId: '42025',
    name: 'Arcos de Jalón',
    population: 1531
  },
  {
    municipalityId: '43148',
    name: 'Tarragona',
    population: 143649
  },
  {
    municipalityId: '43123',
    name: 'Reus',
    population: 111601
  },
  {
    municipalityId: '43163',
    name: 'Vendrell, El',
    population: 41133
  },
  {
    municipalityId: '43038',
    name: 'Cambrils',
    population: 37042
  },
  {
    municipalityId: '43155',
    name: 'Tortosa',
    population: 35997
  },
  {
    municipalityId: '43037',
    name: 'Calafell',
    population: 32624
  },
  {
    municipalityId: '43905',
    name: 'Salou',
    population: 31491
  },
  {
    municipalityId: '43161',
    name: 'Valls',
    population: 25518
  },
  {
    municipalityId: '43171',
    name: 'Vila-seca',
    population: 23917
  },
  {
    municipalityId: '43014',
    name: 'Amposta',
    population: 23080
  },
  {
    municipalityId: '44216',
    name: 'Teruel',
    population: 36655
  },
  {
    municipalityId: '44013',
    name: 'Alcañiz',
    population: 16505
  },
  {
    municipalityId: '44025',
    name: 'Andorra',
    population: 7223
  },
  {
    municipalityId: '44050',
    name: 'Calamocha',
    population: 4655
  },
  {
    municipalityId: '44051',
    name: 'Calanda',
    population: 3745
  },
  {
    municipalityId: '44014',
    name: 'Alcorisa',
    population: 3243
  },
  {
    municipalityId: '44238',
    name: 'Utrillas',
    population: 3069
  },
  {
    municipalityId: '44076',
    name: 'Cella',
    population: 2702
  },
  {
    municipalityId: '44153',
    name: 'Monreal del Campo',
    population: 2578
  },
  {
    municipalityId: '44246',
    name: 'Valderrobres',
    population: 2555
  },
  {
    municipalityId: '45168',
    name: 'Toledo',
    population: 87216
  },
  {
    municipalityId: '45165',
    name: 'Talavera de la Reina',
    population: 83803
  },
  {
    municipalityId: '45081',
    name: 'Illescas',
    population: 33301
  },
  {
    municipalityId: '45161',
    name: 'Seseña',
    population: 30907
  },
  {
    municipalityId: '45121',
    name: 'Ocaña',
    population: 15560
  },
  {
    municipalityId: '45173',
    name: 'Torrijos',
    population: 14307
  },
  {
    municipalityId: '45205',
    name: 'Yuncos',
    population: 13189
  },
  {
    municipalityId: '45066',
    name: 'Fuensalida',
    population: 12669
  },
  {
    municipalityId: '45163',
    name: 'Sonseca',
    population: 11452
  },
  {
    municipalityId: '45142',
    name: 'Quintanar de la Orden',
    population: 11355
  },
  {
    municipalityId: '46250',
    name: 'València',
    population: 840792
  },
  {
    municipalityId: '46244',
    name: 'Torrent',
    population: 90928
  },
  {
    municipalityId: '46131',
    name: 'Gandia',
    population: 83135
  },
  {
    municipalityId: '46190',
    name: 'Paterna',
    population: 76019
  },
  {
    municipalityId: '46220',
    name: 'Sagunt/Sagunto',
    population: 73031
  },
  {
    municipalityId: '46017',
    name: 'Alzira',
    population: 48237
  },
  {
    municipalityId: '46169',
    name: 'Mislata',
    population: 47079
  },
  {
    municipalityId: '46078',
    name: 'Burjassot',
    population: 41299
  },
  {
    municipalityId: '46184',
    name: 'Ontinyent',
    population: 37012
  },
  {
    municipalityId: '46021',
    name: 'Aldaia',
    population: 34630
  },
  {
    municipalityId: '47186',
    name: 'Valladolid',
    population: 302614
  },
  {
    municipalityId: '47076',
    name: 'Laguna de Duero',
    population: 22965
  },
  {
    municipalityId: '47010',
    name: 'Arroyo de la Encomienda',
    population: 22800
  },
  {
    municipalityId: '47085',
    name: 'Medina del Campo',
    population: 20215
  },
  {
    municipalityId: '47052',
    name: 'Cistérniga',
    population: 9489
  },
  {
    municipalityId: '47175',
    name: 'Tudela de Duero',
    population: 8861
  },
  {
    municipalityId: '47165',
    name: 'Tordesillas',
    population: 8773
  },
  {
    municipalityId: '47075',
    name: 'Íscar',
    population: 6493
  },
  {
    municipalityId: '47231',
    name: 'Zaratán',
    population: 6386
  },
  {
    municipalityId: '47007',
    name: 'Aldeamayor de San Martín',
    population: 6290
  },
  {
    municipalityId: '48020',
    name: 'Bilbao',
    population: 351124
  },
  {
    municipalityId: '48013',
    name: 'Barakaldo',
    population: 102986
  },
  {
    municipalityId: '48044',
    name: 'Getxo',
    population: 75752
  },
  {
    municipalityId: '48082',
    name: 'Santurtzi',
    population: 46442
  },
  {
    municipalityId: '48078',
    name: 'Portugalete',
    population: 44843
  },
  {
    municipalityId: '48015',
    name: 'Basauri',
    population: 40274
  },
  {
    municipalityId: '48054',
    name: 'Leioa',
    population: 32748
  },
  {
    municipalityId: '48027',
    name: 'Durango',
    population: 30192
  },
  {
    municipalityId: '48084',
    name: 'Sestao',
    population: 28512
  },
  {
    municipalityId: '48036',
    name: 'Galdakao',
    population: 24776
  },
  {
    municipalityId: '49275',
    name: 'Zamora',
    population: 59815
  },
  {
    municipalityId: '49021',
    name: 'Benavente',
    population: 17309
  },
  {
    municipalityId: '49219',
    name: 'Toro',
    population: 8336
  },
  {
    municipalityId: '49127',
    name: 'Morales del Vino',
    population: 3040
  },
  {
    municipalityId: '49125',
    name: 'Moraleja del Vino',
    population: 1796
  },
  {
    municipalityId: '49261',
    name: 'Villaralbo',
    population: 1782
  },
  {
    municipalityId: '49081',
    name: 'Fuentesaúco',
    population: 1593
  },
  {
    municipalityId: '49250',
    name: 'Villalpando',
    population: 1433
  },
  {
    municipalityId: '49166',
    name: 'Puebla de Sanabria',
    population: 1378
  },
  {
    municipalityId: '49187',
    name: 'San Cristóbal de Entreviñas',
    population: 1328
  },
  {
    municipalityId: '50297',
    name: 'Zaragoza',
    population: 693091
  },
  {
    municipalityId: '50067',
    name: 'Calatayud',
    population: 20158
  },
  {
    municipalityId: '50272',
    name: 'Utebo',
    population: 19116
  },
  {
    municipalityId: '50095',
    name: 'Ejea de los Caballeros',
    population: 17129
  },
  {
    municipalityId: '50089',
    name: 'Cuarte de Huerva',
    population: 15408
  },
  {
    municipalityId: '50251',
    name: 'Tarazona',
    population: 10873
  },
  {
    municipalityId: '50074',
    name: 'Caspe',
    population: 10365
  },
  {
    municipalityId: '50298',
    name: 'Zuera',
    population: 8766
  },
  {
    municipalityId: '50025',
    name: 'Almunia de Doña Godina, La',
    population: 8080
  },
  {
    municipalityId: '50008',
    name: 'Alagón',
    population: 7532
  },
  {
    municipalityId: '51001',
    name: 'Ceuta',
    population: 83143
  },
  {
    municipalityId: '52001',
    name: 'Melilla',
    population: 86432
  }
] AS municipalities
MERGE (m:Municipality { municipalityId: municipalities.municipalityId })
  SET m.name = municipalities.name,
      m.population = municipalities.population
WITH m, municipalities
MATCH (p:Province { provinceId: left(municipalities.municipalityId, 2) })
MERGE (m)-[:BELONGS_TO]->(p);

// Link All Municipalities to The Election
MATCH (election:ElectionProcess { processId: 'GE-2026-29N' })
MATCH (m:Municipality)
MERGE (m)-[:PARTICIPATES_IN]->(election);

// 2.5. ELECTORAL SECTIONS (1 per 1000 inhabitants, ceil)
// sectionId embeds processId so that the same physical section/station in
// different election processes does not collide.
MATCH (election:ElectionProcess { processId: 'GE-2026-29N' })
WITH 1000 AS peoplePerSection, election.processId AS processId
MATCH (m:Municipality)
WITH m, processId, peoplePerSection,
  toInteger(ceil(round(m.population / 100.0) / toFloat(peoplePerSection))) AS sectionCount
UNWIND range(1, sectionCount) AS i
WITH m, processId, right('0000' + toString(i), 4) AS sectionCode
WITH m, processId, sectionCode,
  processId + m.municipalityId + sectionCode AS sectionId
MERGE (section:ElectoralSection { sectionId: sectionId })
  SET section.code = sectionCode
MERGE (m)-[:CONTAINS]->(section);

// 2.6. PEOPLE (real population has been scaled down (by 2 orders of magnitude), split across the sections)
MATCH (m:Municipality)-[:CONTAINS]->(s:ElectoralSection)
WITH m, s ORDER BY s.sectionId
WITH m, collect(s) AS sections, toInteger(round(m.population / 100.0)) AS total
// Random weight per section between 0.8 and 1.2
WITH sections, total, [x IN sections | 0.8 + rand() * 0.4] AS w
WITH sections, total, w, reduce(t = 0.0, x IN w | t + x) AS W,
  reduce(acc = [], x IN w | acc + [coalesce(last(acc), 0.0) + x]) AS cum
// Cumulative boundaries guarantee the section counts sum exactly to total
WITH sections, [i IN range(0, size(w) - 1) |
    toInteger(round(total * cum[i] / W))
    - CASE WHEN i = 0 THEN 0 ELSE toInteger(round(total * cum[i - 1] / W)) END
  ] AS counts
UNWIND range(0, size(sections) - 1) AS idx
WITH sections[idx] AS s, counts[idx] AS n
UNWIND range(1, n) AS i
WITH s,
  rand() AS ageBucket,
  rand() AS ageOffset,
  ['Antonio','Manuel','José','Francisco','David','Juan','Javier','Daniel','Carlos','Miguel',
  'Alejandro','Rafael','Pedro','Pablo','Sergio','Jorge','Luis','Álvaro','Adrián','Iván',
  'Jesús','Ángel','Fernando','Alberto','Rubén','Marcos','Raúl','Diego','Víctor','Óscar',
  'Enrique','Ramón','Andrés','Joaquín','Santiago','Vicente','Mario','Ignacio','Gonzalo','Hugo',
  'Eduardo','Roberto','Jaime','Salvador','Tomás','Guillermo','Héctor','Nicolás','Gabriel','Lorenzo',
  'Joan','Jordi','Josep','Pau','Marc','Albert','Xavier','Aitor','Iker','Unai',
  'María','Carmen','Ana','Laura','Isabel','Marta','Lucía','Paula','Elena','Cristina',
  'Sara','Raquel','Patricia','Rosa','Pilar','Dolores','Teresa','Beatriz','Nuria','Andrea',
  'Josefa','Francisca','Antonia','Mercedes','Concepción','Julia','Silvia','Eva','Alicia','Inés',
  'Sandra','Mónica','Irene','Rocío','Sofía','Claudia','Natalia','Amparo','Montserrat','Verónica',
  'Alba','Noelia','Carla','Marina','Lorena','Gloria','Esther','Ángela','Victoria','Rebeca',
  'Consuelo','Yolanda','Emilia','Anna','Laia','Neus','Amaia','Maite','Itziar','Ane'] AS names,
  ['García','Rodríguez','González','Fernández','López','Martínez','Sánchez','Pérez','Gómez','Martín',
  'Jiménez','Ruiz','Hernández','Díaz','Moreno','Muñoz','Álvarez','Romero','Alonso','Gutiérrez',
  'Navarro','Torres','Domínguez','Vázquez','Ramos','Gil','Ramírez','Serrano','Blanco','Molina',
  'Castro','Ortega','Rubio','Marín','Sanz','Iglesias','Medina','Garrido','Cortés','Castillo',
  'Vargas','Reyes','Cruz','Flores','Herrera','Aguilar','Peña','Prieto','Calvo','Cano',
  'Campos','Vega','Fuentes','Carrasco','Diez','Cabrera','Pascual','Santana','Lozano','Guerrero',
  'Crespo','Soto','León','Mora','Giménez','Márquez','Ibáñez','Santos','Méndez','Nieto',
  'Parra','Lorenzo','Herrero','Arias','Montero','Hidalgo','Gallego','Esteban','Durán','Pastor',
  'Soler','Ferrer','Vidal','Roca','Puig','Pons','Bosch','Costa','Llopis','Segura','Sierra',
  'Aguirre','Etxeberria','Urrutia','Goikoetxea','Larrañaga','Ochoa','Zabala','Bravo','Mendizábal'] AS surnames
WITH s, names, surnames,
  // Age distribution: 6-17 (7%), 18-24 (8%), 25-55 (55%), 56-70 (18%), 71-99 (12%)
  CASE
    WHEN ageBucket < 0.07 THEN 6  + toInteger(ageOffset * 12)
    WHEN ageBucket < 0.15 THEN 18 + toInteger(ageOffset * 7)
    WHEN ageBucket < 0.70 THEN 25 + toInteger(ageOffset * 31)
    WHEN ageBucket < 0.88 THEN 56 + toInteger(ageOffset * 15)
    ELSE                       71 + toInteger(ageOffset * 29)
  END AS age
CREATE (p:Person {
  personId: randomUUID(),
  name:     names[toInteger(rand() * size(names))],
  surname1: surnames[toInteger(rand() * size(surnames))],
  surname2: surnames[toInteger(rand() * size(surnames))],
  age:      age
})
CREATE (p)-[:REGISTERED_IN]->(s);

// 2.7. POLLING STATIONS (1 to 3 per Electoral Section, depending on the
// eligible population: fewer than 18 -> 1, fewer than 27 -> 2, else 3).
// This guarantees that each section always has enough eligible people to
// fill every one of its tables with 9 distinct members.
MATCH (s:ElectoralSection)
OPTIONAL MATCH (s)<-[:REGISTERED_IN]-(p:Person)
  WHERE p.age >= 18
WITH s, count(p) AS eligible
WITH s, eligible,
  CASE
    WHEN eligible < 18 THEN 1
    WHEN eligible < 27 THEN 2
    ELSE 3
  END AS stationCount
UNWIND range(1, stationCount) AS i
WITH s, 'PS' + toString(i) AS stationCode
MERGE (station:PollingStation { stationId: s.sectionId + stationCode })
  SET station.code = stationCode
MERGE (s)-[:CONTAINS]->(station);

// ------------------------------------------------------------
// 3. Easter Egg! (Cameo del autor)
// ------------------------------------------------------------
MATCH (s:ElectoralSection { sectionId: 'GE-2026-29N460170001' })
MERGE (p:Person { name: 'Yassin', surname1: 'Pellicer', surname2: 'Lamla' })
  ON CREATE SET p.personId = randomUUID(),
  p.age = 23
MERGE (p)-[:REGISTERED_IN]->(s)
RETURN p.personId, p.name, p.surname1, p.surname2, p.age, s.sectionId;

MATCH (m:Municipality { municipalityId: '46017' })
SET m.population = 48237;