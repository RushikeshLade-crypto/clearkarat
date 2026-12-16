<?php
/**
 * Framework-free tests for ClearKarat's core rules. Run with:  php tests/standalone/run.php
 * Covers weight maths, purity, the approval state machine, the hash chain,
 * the voice/text draft parser, reconciliation and deadline risk.
 */

spl_autoload_register(function ($class) {
    if (str_starts_with($class, 'App\\Domain\\')) {
        require __DIR__ . '/../../app/Domain/' . substr($class, 11) . '.php';
    }
});

use App\Domain\{Weight, Purity, TransactionStatus as S, TransactionType as T, LedgerHasher, DraftParser, ReconciliationCalculator, DeadlineRisk, DomainRuleException};

$pass = 0; $fail = 0;
function check(string $name, $actual, $expected): void {
    global $pass, $fail;
    if ($actual === $expected) { $pass++; return; }
    $fail++;
    echo "FAIL: {$name}\n  expected: " . var_export($expected, true) . "\n  actual:   " . var_export($actual, true) . "\n";
}
function throws(string $name, callable $fn): void {
    global $pass, $fail;
    try { $fn(); $fail++; echo "FAIL: {$name} (no exception)\n"; } catch (DomainRuleException) { $pass++; }
}

// --- Weight
check('50 g -> mg', Weight::gramsToMg('50'), 50000);
check('12.345 g -> mg', Weight::gramsToMg(12.345), 12345);
check('comma decimal', Weight::gramsToMg('7,5'), 7500);
check('fine of 50g 22K', Weight::fineMg(50000, 916), 45800);
check('fine rounding half-up', Weight::fineMg(1, 500), 1);
check('fine of 10.001g 18K', Weight::fineMg(10001, 750), 7501);
check('2.5% of 45.8g', Weight::percentOf(45800, 2.5), 1145);
check('format', Weight::format(45800), '45.800');
throws('negative weight', fn () => Weight::gramsToMg(-1));
throws('garbage weight', fn () => Weight::gramsToMg('abc'));

// --- Purity
check('22 -> 916', Purity::toFineness(22), 916);
check('"18K" -> 750', Purity::toFineness('18K'), 750);
check('916 stays', Purity::toFineness(916), 916);
check('24 -> 999', Purity::toFineness('24'), 999);
check('label', Purity::label(916), '22K (916)');
throws('purity 50', fn () => Purity::toFineness(50));
throws('purity empty', fn () => Purity::toFineness(''));

// --- State machine
check('draft->pending', S::Draft->canMoveTo(S::Pending), true);
check('draft->approved blocked', S::Draft->canMoveTo(S::Approved), false);
check('pending->approved', S::Pending->canMoveTo(S::Approved), true);
check('approved locked', S::Approved->allowedNext(), []);
throws('approved->draft throws', fn () => S::Approved->assertCanMoveTo(S::Draft));
check('issue effect', T::Issue->balanceEffect(45800), 45800);
check('return effect incl. wastage', T::Return->balanceEffect(40000, 1000), -41000);

// --- Hash chain
$p1 = ['code' => 'CK-1', 'fine_mg' => 45800, 'sequence' => 1];
$p2 = ['code' => 'CK-2', 'fine_mg' => 40000, 'sequence' => 2];
$h1 = LedgerHasher::hash($p1, LedgerHasher::GENESIS);
$h2 = LedgerHasher::hash($p2, $h1);
$chain = [
    ['payload' => $p1, 'prev_hash' => LedgerHasher::GENESIS, 'entry_hash' => $h1, 'sequence' => 1],
    ['payload' => $p2, 'prev_hash' => $h1, 'entry_hash' => $h2, 'sequence' => 2],
];
check('chain valid', LedgerHasher::verify($chain)['valid'], true);
check('key order irrelevant', LedgerHasher::hash(['sequence' => 1, 'fine_mg' => 45800, 'code' => 'CK-1'], LedgerHasher::GENESIS), $h1);
$tampered = $chain; $tampered[0]['payload']['fine_mg'] = 40000;
check('tamper detected', LedgerHasher::verify($tampered)['broken_at'], 1);
check('deletion detected', LedgerHasher::verify([$chain[1]])['valid'], false);
check('empty chain valid', LedgerHasher::verify([])['valid'], true);

// --- Draft parser
$k = [
    ['id' => 2, 'name' => 'Ramesh Sonar', 'name_local' => 'रमेश सोनार'],
    ['id' => 3, 'name' => 'Suresh Pawar', 'name_local' => 'सुरेश पवार'],
    ['id' => 4, 'name' => 'Anil Karmakar', 'name_local' => 'अनिल कर्मकार'],
];
$d = DraftParser::parse('Ramesh la 50 gram 22 carat dila', $k);
check('en/mr: type', $d['type'], 'issue');
check('en/mr: karigar', $d['karigar_id'], 2);
check('en/mr: weight', $d['gross_weight_g'], 50.0);
check('en/mr: purity', $d['purity_fineness'], 916);
check('en/mr: confidence', $d['confidence'], 1.0);

$d = DraftParser::parse('रमेशला ५० ग्राम २२ कॅरेट सोने दिले', $k);
check('devanagari: karigar', $d['karigar_id'], 2);
check('devanagari: weight', $d['gross_weight_g'], 50.0);
check('devanagari: purity', $d['purity_fineness'], 916);
check('devanagari: type', $d['type'], 'issue');

$d = DraftParser::parse('Suresh ne 45.5 gram wapas diya 1.2 gram ghat', $k);
check('return: type', $d['type'], 'return');
check('return: karigar', $d['karigar_id'], 3);
check('return: weight', $d['gross_weight_g'], 45.5);
check('return: wastage', $d['wastage_g'], 1.2);
check('return: purity missing', $d['missing'], ['purity']);

$d = DraftParser::parse('सुरेश कडून 30 ग्राम 18 कॅरेट परत आले', $k);
check('mr return: type', $d['type'], 'return');
check('mr return: karigar', $d['karigar_id'], 3);
check('mr return: purity', $d['purity_fineness'], 750);

$d = DraftParser::parse('अनिल को 20 ग्राम 916 सोना दिया', $k);
check('hi: karigar', $d['karigar_id'], 4);
check('hi: fineness number', $d['purity_fineness'], 916);
check('hi: weight', $d['gross_weight_g'], 20.0);

$d = DraftParser::parse('Give 10g 22k to Mahesh', $k);
check('unknown karigar flagged', in_array('karigar', $d['missing'], true), true);
check('10g parsed', $d['gross_weight_g'], 10.0);
check('22k parsed', $d['purity_fineness'], 916);

// --- Reconciliation
$r = ReconciliationCalculator::compute(5000, [
    ['type' => 'issue', 'fine_mg' => 45800, 'wastage_mg' => 0, 'allowed_wastage_mg' => 0, 'balance_effect_mg' => 45800],
    ['type' => 'return', 'fine_mg' => 40000, 'wastage_mg' => 1500, 'allowed_wastage_mg' => 1000, 'balance_effect_mg' => -41500],
]);
check('recon closing', $r['closing_mg'], 9300);
check('recon excess wastage', $r['excess_wastage_mg'], 500);
check('recon action', $r['proposal']['action'], 'karigar_returns');
check('recon notes count', count($r['proposal']['notes']), 2);
check('recon settled', ReconciliationCalculator::compute(0, [])['proposal']['action'], 'settled');

// --- Deadline risk
check('overdue', DeadlineRisk::assess('2026-12-10', '2026-12-16', 'open', 10000, 0, 1)['level'], 'overdue');
check('not issued, 10 days', DeadlineRisk::assess('2026-12-26', '2026-12-16', 'open', 0, 0, 1)['level'], 'high');
check('2 days, half back', DeadlineRisk::assess('2026-12-18', '2026-12-16', 'open', 10000, 5000, 1)['level'], 'high');
check('12 days, busy karigar', DeadlineRisk::assess('2026-12-28', '2026-12-16', 'open', 10000, 2000, 5)['level'], 'medium');
check('on track', DeadlineRisk::assess('2027-02-01', '2026-12-16', 'open', 10000, 0, 1)['level'], 'on_track');
check('completed', DeadlineRisk::assess('2026-12-01', '2026-12-16', 'completed', 10000, 10000, 1)['level'], 'done');

echo "\n{$pass} passed, {$fail} failed\n";
exit($fail ? 1 : 0);
