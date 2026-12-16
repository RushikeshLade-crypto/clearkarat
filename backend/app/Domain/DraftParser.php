<?php

namespace App\Domain;

/**
 * Turns a spoken or typed instruction (English / Hindi / Marathi, Latin or Devanagari script)
 * into a structured DRAFT transaction. The draft is never auto-approved: a human confirms it
 * and the other party approves it.
 *
 * Examples:
 *   "Ramesh la 50 gram 22 carat dila"            -> issue, Ramesh, 50 g, 916
 *   "रमेशला ५० ग्राम २२ कॅरेट सोने दिले"           -> issue, Ramesh, 50 g, 916
 *   "Suresh ne 45.5 gram wapas diya 1.2 gram ghat" -> return, Suresh, 45.5 g, wastage 1.2 g
 *
 * This rule-based parser works offline and is deterministic, which suits live demos.
 * An LLM or Bhashini-backed parser can implement the same output shape (see AiController).
 */
final class DraftParser
{
    private const WEIGHT_UNIT = '(?:grams?|gramm|gms?|g(?![a-z])|ग्रॅम|ग्राम|ग्रा\.?)';
    private const KARAT_UNIT = '(?:karat|carat|caret|carrot|kt|k(?![a-z])|कॅरेट|कैरेट|कॅरट|कैरट|केरेट|कॅरेटचे|कॅरेटचा|कैरेट\s*का)';
    private const WASTAGE_WORD = '(?:wastage|waste|ghaat|ghatt|ghat|घट|घाट|वेस्टेज|झीज)';
    private const RETURN_WORDS = '(?:parat|wapas|vapas|vaapas|wapis|returned|return|received|recieved|jama|परत|वापस|वापिस|मिळाले|मिळाला|जमा|लौटाया)';
    private const ISSUE_WORDS = '(?:dila|dile|dili|diya|diye|dia|issued|issue|gave|given|sent|send|दिला|दिले|दिली|दिया|दिए|दिये|सोपवले|भेजा)';
    private const SUFFIXES = ['', 'la', 'ला', 'ko', 'को', 'ne', 'ने', 'kade', 'कडे', 'kadun', 'कडून', 'se', 'से', 'chya', 'च्या', 'cha', 'चा', 'ji', 'जी', 'bhau', 'भाऊ'];

    /**
     * @param array<int, array{id:int, name:string, name_local?:?string}> $karigars
     */
    public static function parse(string $text, array $karigars = []): array
    {
        $original = $text;
        $t = self::normalise($text);
        $result = [
            'type' => null,
            'karigar_id' => null,
            'karigar_name' => null,
            'karigar_candidates' => [],
            'gross_weight_g' => null,
            'purity_fineness' => null,
            'wastage_g' => null,
            'confidence' => 0.0,
            'missing' => [],
            'raw_text' => $original,
        ];
        $score = 0;

        // 1. Wastage ("1.2 gram ghat" or "ghat 1.2")
        $num = '(\d+(?:\.\d+)?)';
        if (preg_match('/' . $num . '\s*' . self::WEIGHT_UNIT . '?\s*' . self::WASTAGE_WORD . '/u', $t, $m, PREG_OFFSET_CAPTURE)
            || preg_match('/' . self::WASTAGE_WORD . '\s*(?:of\s*)?' . $num . '\s*' . self::WEIGHT_UNIT . '?/u', $t, $m, PREG_OFFSET_CAPTURE)) {
            $result['wastage_g'] = (float) $m[1][0];
            $t = self::blank($t, $m[0][1], strlen($m[0][0]));
        }

        // 2. Purity: karat with unit, else a standard fineness number
        if (preg_match('/(\d{1,2}(?:\.\d+)?)\s*' . self::KARAT_UNIT . '/u', $t, $m, PREG_OFFSET_CAPTURE)) {
            try {
                $result['purity_fineness'] = Purity::toFineness($m[1][0]);
                $score += 1;
            } catch (DomainRuleException) {
            }
            $t = self::blank($t, $m[0][1], strlen($m[0][0]));
        } elseif (preg_match('/(?<!\d)(999|995|958|916|875|833|750|585)(?!\d)(?!\s*' . self::WEIGHT_UNIT . ')/u', $t, $m, PREG_OFFSET_CAPTURE)) {
            $result['purity_fineness'] = (int) $m[1][0];
            $score += 1;
            $t = self::blank($t, $m[0][1], strlen($m[0][0]));
        }

        // 3. Gross weight: number with a weight unit, else a lone remaining number
        if (preg_match('/' . $num . '\s*' . self::WEIGHT_UNIT . '/u', $t, $m, PREG_OFFSET_CAPTURE)) {
            $result['gross_weight_g'] = (float) $m[1][0];
            $score += 1;
        } elseif (preg_match_all('/(?<![\d.])(\d+(?:\.\d+)?)(?![\d.])/u', $t, $all) && count($all[1]) === 1) {
            $result['gross_weight_g'] = (float) $all[1][0];
            $score += 0.5;
        }

        // 4. Direction
        if (preg_match('/' . self::RETURN_WORDS . '/u', $t)) {
            $result['type'] = 'return';
            $score += 1;
        } elseif (preg_match('/' . self::ISSUE_WORDS . '/u', $t)) {
            $result['type'] = 'issue';
            $score += 1;
        }

        // 5. Karigar name
        [$best, $candidates] = self::matchKarigar($t, $karigars);
        if ($best !== null) {
            $result['karigar_id'] = $best['id'];
            $result['karigar_name'] = $best['name'];
            $score += 1;
        }
        $result['karigar_candidates'] = $candidates;

        foreach (['type' => 'type', 'karigar_id' => 'karigar', 'gross_weight_g' => 'weight', 'purity_fineness' => 'purity'] as $key => $label) {
            if ($result[$key] === null) {
                $result['missing'][] = $label;
            }
        }
        $result['confidence'] = round(min(1, $score / 4), 2);

        return $result;
    }

    private static function normalise(string $text): string
    {
        $text = strtr($text, ['०' => '0', '१' => '1', '२' => '2', '३' => '3', '४' => '4', '५' => '5', '६' => '6', '७' => '7', '८' => '8', '९' => '9', ',' => '.']);
        $text = mb_strtolower($text, 'UTF-8');
        // "50gm" / "22k" stay as is; collapse whitespace
        return trim(preg_replace('/\s+/u', ' ', $text));
    }

    private static function blank(string $t, int $offset, int $length): string
    {
        return substr($t, 0, $offset) . str_repeat(' ', $length) . substr($t, $offset + $length);
    }

    /** @return array{0: ?array, 1: list<array{id:int,name:string}>} */
    private static function matchKarigar(string $t, array $karigars): array
    {
        preg_match_all('/[\p{L}\p{M}]+/u', $t, $m);
        $tokens = $m[0];
        $scores = [];
        foreach ($karigars as $k) {
            $names = [];
            foreach ([$k['name'] ?? '', $k['name_local'] ?? ''] as $full) {
                foreach (preg_split('/\s+/u', mb_strtolower((string) $full, 'UTF-8')) as $part) {
                    if (mb_strlen($part) >= 3) {
                        $names[] = $part;
                    }
                }
            }
            $s = 0;
            foreach (array_unique($names) as $i => $part) {
                foreach ($tokens as $tok) {
                    if (str_starts_with($tok, $part) && in_array(mb_substr($tok, mb_strlen($part)), self::SUFFIXES, true)) {
                        $s += 1;
                        break;
                    }
                }
            }
            if ($s > 0) {
                $scores[] = ['k' => $k, 's' => $s];
            }
        }
        usort($scores, fn ($a, $b) => $b['s'] <=> $a['s']);
        $candidates = array_map(fn ($x) => ['id' => $x['k']['id'], 'name' => $x['k']['name']], $scores);
        if (!$scores) {
            return [null, []];
        }
        if (count($scores) > 1 && $scores[0]['s'] === $scores[1]['s']) {
            return [null, $candidates]; // ambiguous: let the user pick
        }

        return [$scores[0]['k'], $candidates];
    }
}
