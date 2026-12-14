class IsoCountry {
  final String code;
  final String name;

  const IsoCountry({required this.code, required this.name});

  String get flagEmoji => IsoCountries.flagForCode(code);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is IsoCountry && runtimeType == other.runtimeType && code == other.code;

  @override
  int get hashCode => code.hashCode;
}

class IsoCountries {
  static const String worldwideCode = 'ALL';
  static const String worldwideName = 'Worldwide';
  static const String worldwideFlag = '🌐';

  static const IsoCountry worldwideFilter = IsoCountry(
    code: worldwideCode,
    name: worldwideName,
  );

  static const List<IsoCountry> popular = [
    IsoCountry(code: 'PK', name: 'Pakistan'),
    IsoCountry(code: 'SA', name: 'Saudi Arabia'),
    IsoCountry(code: 'AE', name: 'United Arab Emirates'),
    IsoCountry(code: 'US', name: 'United States'),
    IsoCountry(code: 'GB', name: 'United Kingdom'),
    IsoCountry(code: 'IN', name: 'India'),
    IsoCountry(code: 'TR', name: 'Turkey'),
    IsoCountry(code: 'EG', name: 'Egypt'),
    IsoCountry(code: 'ID', name: 'Indonesia'),
    IsoCountry(code: 'MY', name: 'Malaysia'),
  ];

  static const List<IsoCountry> all = [
    IsoCountry(code: 'AD', name: 'Andorra'),
    IsoCountry(code: 'AE', name: 'United Arab Emirates'),
    IsoCountry(code: 'AF', name: 'Afghanistan'),
    IsoCountry(code: 'AG', name: 'Antigua and Barbuda'),
    IsoCountry(code: 'AI', name: 'Anguilla'),
    IsoCountry(code: 'AL', name: 'Albania'),
    IsoCountry(code: 'AM', name: 'Armenia'),
    IsoCountry(code: 'AO', name: 'Angola'),
    IsoCountry(code: 'AQ', name: 'Antarctica'),
    IsoCountry(code: 'AR', name: 'Argentina'),
    IsoCountry(code: 'AS', name: 'American Samoa'),
    IsoCountry(code: 'AT', name: 'Austria'),
    IsoCountry(code: 'AU', name: 'Australia'),
    IsoCountry(code: 'AW', name: 'Aruba'),
    IsoCountry(code: 'AX', name: 'Aland Islands'),
    IsoCountry(code: 'AZ', name: 'Azerbaijan'),
    IsoCountry(code: 'BA', name: 'Bosnia and Herzegovina'),
    IsoCountry(code: 'BB', name: 'Barbados'),
    IsoCountry(code: 'BD', name: 'Bangladesh'),
    IsoCountry(code: 'BE', name: 'Belgium'),
    IsoCountry(code: 'BF', name: 'Burkina Faso'),
    IsoCountry(code: 'BG', name: 'Bulgaria'),
    IsoCountry(code: 'BH', name: 'Bahrain'),
    IsoCountry(code: 'BI', name: 'Burundi'),
    IsoCountry(code: 'BJ', name: 'Benin'),
    IsoCountry(code: 'BL', name: 'Saint Barthelemy'),
    IsoCountry(code: 'BM', name: 'Bermuda'),
    IsoCountry(code: 'BN', name: 'Brunei Darussalam'),
    IsoCountry(code: 'BO', name: 'Bolivia'),
    IsoCountry(code: 'BQ', name: 'Bonaire, Sint Eustatius and Saba'),
    IsoCountry(code: 'BR', name: 'Brazil'),
    IsoCountry(code: 'BS', name: 'Bahamas'),
    IsoCountry(code: 'BT', name: 'Bhutan'),
    IsoCountry(code: 'BV', name: 'Bouvet Island'),
    IsoCountry(code: 'BW', name: 'Botswana'),
    IsoCountry(code: 'BY', name: 'Belarus'),
    IsoCountry(code: 'BZ', name: 'Belize'),
    IsoCountry(code: 'CA', name: 'Canada'),
    IsoCountry(code: 'CC', name: 'Cocos (Keeling) Islands'),
    IsoCountry(code: 'CD', name: 'Congo, Democratic Republic of the'),
    IsoCountry(code: 'CF', name: 'Central African Republic'),
    IsoCountry(code: 'CG', name: 'Congo'),
    IsoCountry(code: 'CH', name: 'Switzerland'),
    IsoCountry(code: 'CI', name: "Cote d'Ivoire"),
    IsoCountry(code: 'CK', name: 'Cook Islands'),
    IsoCountry(code: 'CL', name: 'Chile'),
    IsoCountry(code: 'CM', name: 'Cameroon'),
    IsoCountry(code: 'CN', name: 'China'),
    IsoCountry(code: 'CO', name: 'Colombia'),
    IsoCountry(code: 'CR', name: 'Costa Rica'),
    IsoCountry(code: 'CU', name: 'Cuba'),
    IsoCountry(code: 'CV', name: 'Cabo Verde'),
    IsoCountry(code: 'CW', name: 'Curacao'),
    IsoCountry(code: 'CX', name: 'Christmas Island'),
    IsoCountry(code: 'CY', name: 'Cyprus'),
    IsoCountry(code: 'CZ', name: 'Czechia'),
    IsoCountry(code: 'DE', name: 'Germany'),
    IsoCountry(code: 'DJ', name: 'Djibouti'),
    IsoCountry(code: 'DK', name: 'Denmark'),
    IsoCountry(code: 'DM', name: 'Dominica'),
    IsoCountry(code: 'DO', name: 'Dominican Republic'),
    IsoCountry(code: 'DZ', name: 'Algeria'),
    IsoCountry(code: 'EC', name: 'Ecuador'),
    IsoCountry(code: 'EE', name: 'Estonia'),
    IsoCountry(code: 'EG', name: 'Egypt'),
    IsoCountry(code: 'EH', name: 'Western Sahara'),
    IsoCountry(code: 'ER', name: 'Eritrea'),
    IsoCountry(code: 'ES', name: 'Spain'),
    IsoCountry(code: 'ET', name: 'Ethiopia'),
    IsoCountry(code: 'FI', name: 'Finland'),
    IsoCountry(code: 'FJ', name: 'Fiji'),
    IsoCountry(code: 'FK', name: 'Falkland Islands (Malvinas)'),
    IsoCountry(code: 'FM', name: 'Micronesia'),
    IsoCountry(code: 'FO', name: 'Faroe Islands'),
    IsoCountry(code: 'FR', name: 'France'),
    IsoCountry(code: 'GA', name: 'Gabon'),
    IsoCountry(code: 'GB', name: 'United Kingdom'),
    IsoCountry(code: 'GD', name: 'Grenada'),
    IsoCountry(code: 'GE', name: 'Georgia'),
    IsoCountry(code: 'GF', name: 'French Guiana'),
    IsoCountry(code: 'GG', name: 'Guernsey'),
    IsoCountry(code: 'GH', name: 'Ghana'),
    IsoCountry(code: 'GI', name: 'Gibraltar'),
    IsoCountry(code: 'GL', name: 'Greenland'),
    IsoCountry(code: 'GM', name: 'Gambia'),
    IsoCountry(code: 'GN', name: 'Guinea'),
    IsoCountry(code: 'GP', name: 'Guadeloupe'),
    IsoCountry(code: 'GQ', name: 'Equatorial Guinea'),
    IsoCountry(code: 'GR', name: 'Greece'),
    IsoCountry(code: 'GS', name: 'South Georgia and the South Sandwich Islands'),
    IsoCountry(code: 'GT', name: 'Guatemala'),
    IsoCountry(code: 'GU', name: 'Guam'),
    IsoCountry(code: 'GW', name: 'Guinea-Bissau'),
    IsoCountry(code: 'GY', name: 'Guyana'),
    IsoCountry(code: 'HK', name: 'Hong Kong'),
    IsoCountry(code: 'HM', name: 'Heard Island and McDonald Islands'),
    IsoCountry(code: 'HN', name: 'Honduras'),
    IsoCountry(code: 'HR', name: 'Croatia'),
    IsoCountry(code: 'HT', name: 'Haiti'),
    IsoCountry(code: 'HU', name: 'Hungary'),
    IsoCountry(code: 'ID', name: 'Indonesia'),
    IsoCountry(code: 'IE', name: 'Ireland'),
    IsoCountry(code: 'IL', name: 'Israel'),
    IsoCountry(code: 'IM', name: 'Isle of Man'),
    IsoCountry(code: 'IN', name: 'India'),
    IsoCountry(code: 'IO', name: 'British Indian Ocean Territory'),
    IsoCountry(code: 'IQ', name: 'Iraq'),
    IsoCountry(code: 'IR', name: 'Iran'),
    IsoCountry(code: 'IS', name: 'Iceland'),
    IsoCountry(code: 'IT', name: 'Italy'),
    IsoCountry(code: 'JE', name: 'Jersey'),
    IsoCountry(code: 'JM', name: 'Jamaica'),
    IsoCountry(code: 'JO', name: 'Jordan'),
    IsoCountry(code: 'JP', name: 'Japan'),
    IsoCountry(code: 'KE', name: 'Kenya'),
    IsoCountry(code: 'KG', name: 'Kyrgyzstan'),
    IsoCountry(code: 'KH', name: 'Cambodia'),
    IsoCountry(code: 'KI', name: 'Kiribati'),
    IsoCountry(code: 'KM', name: 'Comoros'),
    IsoCountry(code: 'KN', name: 'Saint Kitts and Nevis'),
    IsoCountry(code: 'KP', name: "Korea, Democratic People's Republic of"),
    IsoCountry(code: 'KR', name: 'South Korea'),
    IsoCountry(code: 'KW', name: 'Kuwait'),
    IsoCountry(code: 'KY', name: 'Cayman Islands'),
    IsoCountry(code: 'KZ', name: 'Kazakhstan'),
    IsoCountry(code: 'LA', name: "Lao People's Democratic Republic"),
    IsoCountry(code: 'LB', name: 'Lebanon'),
    IsoCountry(code: 'LC', name: 'Saint Lucia'),
    IsoCountry(code: 'LI', name: 'Liechtenstein'),
    IsoCountry(code: 'LK', name: 'Sri Lanka'),
    IsoCountry(code: 'LR', name: 'Liberia'),
    IsoCountry(code: 'LS', name: 'Lesotho'),
    IsoCountry(code: 'LT', name: 'Lithuania'),
    IsoCountry(code: 'LU', name: 'Luxembourg'),
    IsoCountry(code: 'LV', name: 'Latvia'),
    IsoCountry(code: 'LY', name: 'Libya'),
    IsoCountry(code: 'MA', name: 'Morocco'),
    IsoCountry(code: 'MC', name: 'Monaco'),
    IsoCountry(code: 'MD', name: 'Moldova'),
    IsoCountry(code: 'ME', name: 'Montenegro'),
    IsoCountry(code: 'MF', name: 'Saint Martin (French part)'),
    IsoCountry(code: 'MG', name: 'Madagascar'),
    IsoCountry(code: 'MH', name: 'Marshall Islands'),
    IsoCountry(code: 'MK', name: 'North Macedonia'),
    IsoCountry(code: 'ML', name: 'Mali'),
    IsoCountry(code: 'MM', name: 'Myanmar'),
    IsoCountry(code: 'MN', name: 'Mongolia'),
    IsoCountry(code: 'MO', name: 'Macao'),
    IsoCountry(code: 'MP', name: 'Northern Mariana Islands'),
    IsoCountry(code: 'MQ', name: 'Martinique'),
    IsoCountry(code: 'MR', name: 'Mauritania'),
    IsoCountry(code: 'MS', name: 'Montserrat'),
    IsoCountry(code: 'MT', name: 'Malta'),
    IsoCountry(code: 'MU', name: 'Mauritius'),
    IsoCountry(code: 'MV', name: 'Maldives'),
    IsoCountry(code: 'MW', name: 'Malawi'),
    IsoCountry(code: 'MX', name: 'Mexico'),
    IsoCountry(code: 'MY', name: 'Malaysia'),
    IsoCountry(code: 'MZ', name: 'Mozambique'),
    IsoCountry(code: 'NA', name: 'Namibia'),
    IsoCountry(code: 'NC', name: 'New Caledonia'),
    IsoCountry(code: 'NE', name: 'Niger'),
    IsoCountry(code: 'NF', name: 'Norfolk Island'),
    IsoCountry(code: 'NG', name: 'Nigeria'),
    IsoCountry(code: 'NI', name: 'Nicaragua'),
    IsoCountry(code: 'NL', name: 'Netherlands'),
    IsoCountry(code: 'NO', name: 'Norway'),
    IsoCountry(code: 'NP', name: 'Nepal'),
    IsoCountry(code: 'NR', name: 'Nauru'),
    IsoCountry(code: 'NU', name: 'Niue'),
    IsoCountry(code: 'NZ', name: 'New Zealand'),
    IsoCountry(code: 'OM', name: 'Oman'),
    IsoCountry(code: 'PA', name: 'Panama'),
    IsoCountry(code: 'PE', name: 'Peru'),
    IsoCountry(code: 'PF', name: 'French Polynesia'),
    IsoCountry(code: 'PG', name: 'Papua New Guinea'),
    IsoCountry(code: 'PH', name: 'Philippines'),
    IsoCountry(code: 'PK', name: 'Pakistan'),
    IsoCountry(code: 'PL', name: 'Poland'),
    IsoCountry(code: 'PM', name: 'Saint Pierre and Miquelon'),
    IsoCountry(code: 'PN', name: 'Pitcairn'),
    IsoCountry(code: 'PR', name: 'Puerto Rico'),
    IsoCountry(code: 'PS', name: 'Palestine, State of'),
    IsoCountry(code: 'PT', name: 'Portugal'),
    IsoCountry(code: 'PW', name: 'Palau'),
    IsoCountry(code: 'PY', name: 'Paraguay'),
    IsoCountry(code: 'QA', name: 'Qatar'),
    IsoCountry(code: 'RE', name: 'Reunion'),
    IsoCountry(code: 'RO', name: 'Romania'),
    IsoCountry(code: 'RS', name: 'Serbia'),
    IsoCountry(code: 'RU', name: 'Russia'),
    IsoCountry(code: 'RW', name: 'Rwanda'),
    IsoCountry(code: 'SA', name: 'Saudi Arabia'),
    IsoCountry(code: 'SB', name: 'Solomon Islands'),
    IsoCountry(code: 'SC', name: 'Seychelles'),
    IsoCountry(code: 'SD', name: 'Sudan'),
    IsoCountry(code: 'SE', name: 'Sweden'),
    IsoCountry(code: 'SG', name: 'Singapore'),
    IsoCountry(code: 'SH', name: 'Saint Helena, Ascension and Tristan da Cunha'),
    IsoCountry(code: 'SI', name: 'Slovenia'),
    IsoCountry(code: 'SJ', name: 'Svalbard and Jan Mayen'),
    IsoCountry(code: 'SK', name: 'Slovakia'),
    IsoCountry(code: 'SL', name: 'Sierra Leone'),
    IsoCountry(code: 'SM', name: 'San Marino'),
    IsoCountry(code: 'SN', name: 'Senegal'),
    IsoCountry(code: 'SO', name: 'Somalia'),
    IsoCountry(code: 'SR', name: 'Suriname'),
    IsoCountry(code: 'SS', name: 'South Sudan'),
    IsoCountry(code: 'ST', name: 'Sao Tome and Principe'),
    IsoCountry(code: 'SV', name: 'El Salvador'),
    IsoCountry(code: 'SX', name: 'Sint Maarten (Dutch part)'),
    IsoCountry(code: 'SY', name: 'Syrian Arab Republic'),
    IsoCountry(code: 'SZ', name: 'Eswatini'),
    IsoCountry(code: 'TC', name: 'Turks and Caicos Islands'),
    IsoCountry(code: 'TD', name: 'Chad'),
    IsoCountry(code: 'TF', name: 'French Southern Territories'),
    IsoCountry(code: 'TG', name: 'Togo'),
    IsoCountry(code: 'TH', name: 'Thailand'),
    IsoCountry(code: 'TJ', name: 'Tajikistan'),
    IsoCountry(code: 'TK', name: 'Tokelau'),
    IsoCountry(code: 'TL', name: 'Timor-Leste'),
    IsoCountry(code: 'TM', name: 'Turkmenistan'),
    IsoCountry(code: 'TN', name: 'Tunisia'),
    IsoCountry(code: 'TO', name: 'Tonga'),
    IsoCountry(code: 'TR', name: 'Turkey'),
    IsoCountry(code: 'TT', name: 'Trinidad and Tobago'),
    IsoCountry(code: 'TV', name: 'Tuvalu'),
    IsoCountry(code: 'TW', name: 'Taiwan'),
    IsoCountry(code: 'TZ', name: 'Tanzania'),
    IsoCountry(code: 'UA', name: 'Ukraine'),
    IsoCountry(code: 'UG', name: 'Uganda'),
    IsoCountry(code: 'UM', name: 'United States Minor Outlying Islands'),
    IsoCountry(code: 'US', name: 'United States'),
    IsoCountry(code: 'UY', name: 'Uruguay'),
    IsoCountry(code: 'UZ', name: 'Uzbekistan'),
    IsoCountry(code: 'VA', name: 'Holy See'),
    IsoCountry(code: 'VC', name: 'Saint Vincent and the Grenadines'),
    IsoCountry(code: 'VE', name: 'Venezuela'),
    IsoCountry(code: 'VG', name: 'Virgin Islands (British)'),
    IsoCountry(code: 'VI', name: 'Virgin Islands (U.S.)'),
    IsoCountry(code: 'VN', name: 'Vietnam'),
    IsoCountry(code: 'VU', name: 'Vanuatu'),
    IsoCountry(code: 'WF', name: 'Wallis and Futuna'),
    IsoCountry(code: 'WS', name: 'Samoa'),
    IsoCountry(code: 'YE', name: 'Yemen'),
    IsoCountry(code: 'YT', name: 'Mayotte'),
    IsoCountry(code: 'ZA', name: 'South Africa'),
    IsoCountry(code: 'ZM', name: 'Zambia'),
    IsoCountry(code: 'ZW', name: 'Zimbabwe'),
  ];

  static final Map<String, IsoCountry> _byCode = {
    for (final c in all) c.code: c,
  };

  static final Map<String, IsoCountry> _byNameLower = {
    for (final c in all) c.name.toLowerCase(): c,
  };

  static String normalizeCode(String? raw) {
    if (raw == null) return '';
    return raw.trim().toUpperCase();
  }

  static bool isValidCode(String? raw) {
    final code = normalizeCode(raw);
    return _byCode.containsKey(code);
  }

  static IsoCountry? findByCode(String? raw) {
    final code = normalizeCode(raw);
    if (code.isEmpty) return null;
    if (_byCode.containsKey(code)) return _byCode[code];
    final lower = raw!.trim().toLowerCase();
    return _byNameLower[lower];
  }

  static String flagForCode(String? raw) {
    final code = normalizeCode(raw);
    if (code == worldwideCode) return worldwideFlag;
    if (code.length != 2 || !_byCode.containsKey(code)) {
      return worldwideFlag;
    }
    const base = 0x1F1E6;
    final first = base + (code.codeUnitAt(0) - 65);
    final second = base + (code.codeUnitAt(1) - 65);
    return String.fromCharCodes([first, second]);
  }

  static ({String code, String name, String flag, bool isKnown}) resolveDisplay(
    String? rawCode, {
    String? legacyName,
    String? legacyFlag,
  }) {
    final match = findByCode(rawCode) ?? findByCode(legacyName);
    if (match != null) {
      return (
        code: match.code,
        name: match.name,
        flag: flagForCode(match.code),
        isKnown: true,
      );
    }
    final cleanName = (legacyName ?? '').trim();
    final cleanFlag = (legacyFlag ?? '').trim();
    return (
      code: '',
      name: cleanName.isNotEmpty && cleanName.toLowerCase() != 'unknown'
          ? cleanName
          : 'Unset',
      flag: cleanFlag.isNotEmpty ? cleanFlag : worldwideFlag,
      isKnown: false,
    );
  }

  static List<IsoCountry> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all
        .where(
          (c) =>
              c.name.toLowerCase().contains(q) ||
              c.code.toLowerCase().contains(q),
        )
        .toList();
  }
}
