import { useRef, useState } from 'react';
import { api } from '../api';
import type { Draft } from '../types';

const LANGS = [
  { code: 'mr-IN', label: 'मराठी' },
  { code: 'hi-IN', label: 'हिंदी' },
  { code: 'en-IN', label: 'English' },
];

// eslint-disable-next-line @typescript-eslint/no-explicit-any
type Recognition = any;

/** Speak or type an instruction ("Ramesh la 50 gram 22 carat dila"); returns a structured draft. */
export function VoiceInput({ onDraft }: { onDraft: (d: Draft) => void }) {
  const [text, setText] = useState('');
  const [lang, setLang] = useState('mr-IN');
  const [listening, setListening] = useState(false);
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState<string | null>(null);
  const recRef = useRef<Recognition>(null);

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const SR = (window as any).SpeechRecognition ?? (window as any).webkitSpeechRecognition;

  const parse = async (value: string) => {
    if (!value.trim()) return;
    setBusy(true);
    setNote(null);
    try {
      const res = await api<{ data: Draft }>('/ai/parse', { body: { text: value } });
      onDraft(res.data);
      const d = res.data;
      setNote(d.missing.length ? `Filled what I understood. Please add: ${d.missing.join(', ')}.` : 'Form filled. Check the values, then send for approval.');
    } catch (e) {
      setNote((e as Error).message);
    } finally {
      setBusy(false);
    }
  };

  const listen = () => {
    if (!SR) {
      setNote('Voice input needs Chrome or Edge. You can type the sentence instead.');
      return;
    }
    if (listening) {
      recRef.current?.stop();
      return;
    }
    const rec: Recognition = new SR();
    rec.lang = lang;
    rec.interimResults = true;
    rec.maxAlternatives = 1;
    rec.onresult = (e: Recognition) => {
      const said = Array.from(e.results as ArrayLike<Recognition>).map((r: Recognition) => r[0].transcript).join(' ');
      setText(said);
      if (e.results[e.results.length - 1].isFinal) parse(said);
    };
    rec.onerror = (e: Recognition) => setNote(`Microphone: ${e.error}`);
    rec.onend = () => setListening(false);
    recRef.current = rec;
    setListening(true);
    setNote(null);
    rec.start();
  };

  return (
    <div className="voice">
      <div className="voice-row">
        <button type="button" className={`mic ${listening ? 'mic-on' : ''}`} onClick={listen} aria-label={listening ? 'Stop listening' : 'Speak'}>
          {listening ? '■' : '🎙'}
        </button>
        <input
          className="voice-text"
          value={text}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && (e.preventDefault(), parse(text))}
          placeholder='Speak or type, e.g. "Ramesh la 50 gram 22 carat dila"'
        />
        <select value={lang} onChange={(e) => setLang(e.target.value)} aria-label="Voice language">
          {LANGS.map((l) => <option key={l.code} value={l.code}>{l.label}</option>)}
        </select>
        <button type="button" className="btn btn-secondary" disabled={busy || !text.trim()} onClick={() => parse(text)}>
          {busy ? 'Reading…' : 'Fill form'}
        </button>
      </div>
      {note && <div className="voice-note">{note}</div>}
    </div>
  );
}
