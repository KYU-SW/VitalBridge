const hamerSource = 'https://doi.org/10.1111/sms.14173';
const liverSource = 'https://doi.org/10.3389/fphys.2022.894044';

typedef StudyEstimate = ({
  String marker,
  String unit,
  double value,
  double low,
  double high,
});

/// Estimates for a difference between hypothetical group mean step counts.
List<StudyEstimate>? compareStudyStepGroups(int reference, int comparison) {
  const minimum = 1128;
  const maximum = 10000;
  if (reference < minimum ||
      reference > maximum ||
      comparison < minimum ||
      comparison > maximum) {
    return null;
  }

  final difference = (comparison - reference) / 1000;
  const perThousand = <StudyEstimate>[
    (
      marker: 'HbA1c',
      unit: '%p',
      value: -0.58 * 0.09148,
      low: -0.76 * 0.09148,
      high: -0.41 * 0.09148,
    ),
    (
      marker: '중성지방',
      unit: 'mg/dL',
      value: -0.04 * 88.57,
      low: -0.08 * 88.57,
      high: -0.01 * 88.57,
    ),
    (
      marker: 'HDL',
      unit: 'mg/dL',
      value: 0.034 * 38.67,
      low: 0.026 * 38.67,
      high: 0.042 * 38.67,
    ),
  ];
  return [
    for (final estimate in perThousand)
      (
        marker: estimate.marker,
        unit: estimate.unit,
        value: estimate.value * difference,
        low: (difference < 0 ? estimate.high : estimate.low) * difference,
        high: (difference < 0 ? estimate.low : estimate.high) * difference,
      ),
  ];
}

const exerciseBloodPressure = <StudyEstimate>[
  (marker: '수축기 혈압', unit: 'mmHg', value: -7.23, low: -9.08, high: -5.39),
  (marker: '이완기 혈압', unit: 'mmHg', value: -5.58, low: -6.90, high: -4.27),
];

const exerciseLipids = <StudyEstimate>[
  (marker: '총콜레스테롤', unit: 'mg/dL', value: -5.90, low: -8.14, high: -3.65),
  (marker: 'LDL', unit: 'mg/dL', value: -7.22, low: -9.08, high: -5.35),
  (marker: 'HDL', unit: 'mg/dL', value: 2.11, low: 1.43, high: 2.79),
  (marker: '중성지방', unit: 'mg/dL', value: -8.01, low: -10.45, high: -5.58),
];

const exerciseLiver = <StudyEstimate>[
  (marker: 'ALT', unit: 'U/L', value: -5.27, low: -8.84, high: -1.70),
  (marker: 'AST', unit: 'U/L', value: -4.93, low: -7.94, high: -1.91),
];

const lookAheadSource = 'https://pmc.ncbi.nlm.nih.gov/articles/PMC2665929/';

typedef LookAheadOutcome = ({
  String marker,
  String unit,
  double controlChange,
  double interventionChange,
});

// The reported Change/Difference rows, not subtraction of rounded visit means.
const lookAheadOutcomes = <LookAheadOutcome>[
  (
    marker: 'HbA1c',
    unit: '%p',
    controlChange: -0.14,
    interventionChange: -0.64,
  ),
  (
    marker: '공복혈당',
    unit: 'mg/dL',
    controlChange: -7.2,
    interventionChange: -21.5,
  ),
  (
    marker: '수축기혈압',
    unit: 'mmHg',
    controlChange: -2.8,
    interventionChange: -6.8,
  ),
  (
    marker: '이완기혈압',
    unit: 'mmHg',
    controlChange: -1.8,
    interventionChange: -3.0,
  ),
  (marker: 'HDL', unit: 'mg/dL', controlChange: 1.4, interventionChange: 3.4),
  (marker: 'LDL', unit: 'mg/dL', controlChange: -5.7, interventionChange: -5.2),
  (
    marker: '중성지방',
    unit: 'mg/dL',
    controlChange: -14.6,
    interventionChange: -30.3,
  ),
];
