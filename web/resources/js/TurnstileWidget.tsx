import { useEffect, useImperativeHandle, useRef, useState, type Ref } from 'react';

type RenderOptions = {
    sitekey: string;
    language: string;
    theme: 'light';
    size: 'flexible';
    'response-field': boolean;
    callback: (token: string) => void;
    'expired-callback': () => void;
    'timeout-callback': () => void;
    'error-callback': (code: string) => void;
};

type TurnstileApi = {
    render: (container: HTMLElement, options: RenderOptions) => string | undefined;
    reset: (widgetId: string) => void;
    remove: (widgetId: string) => void;
};

declare global {
    interface Window { turnstile?: TurnstileApi }
}

export type TurnstileHandle = { reset: () => void };

const SCRIPT_URL = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
let loading: Promise<TurnstileApi> | null = null;

function loadTurnstile(): Promise<TurnstileApi> {
    if (window.turnstile) return Promise.resolve(window.turnstile);

    return loading ??= new Promise<TurnstileApi>((resolve, reject) => {
        const script = document.createElement('script');
        const fail = () => {
            // Dilepas agar percobaan berikutnya memuat ulang skripnya.
            script.remove();
            loading = null;
            reject(new Error('Turnstile gagal dimuat.'));
        };
        script.src = SCRIPT_URL;
        script.async = true;
        script.onload = () => window.turnstile ? resolve(window.turnstile) : fail();
        script.onerror = fail;
        document.head.append(script);
    });
}

/** Captcha Cloudflare Turnstile. `onToken` menerima teks kosong saat token tidak berlaku lagi. */
export default function TurnstileWidget({ siteKey, onToken, ref }: { siteKey: string; onToken: (token: string) => void; ref?: Ref<TurnstileHandle> }) {
    const container = useRef<HTMLDivElement>(null);
    const widgetId = useRef<string | undefined>(undefined);
    const latestOnToken = useRef(onToken);
    const [failed, setFailed] = useState(false);
    const [attempt, setAttempt] = useState(0);

    useEffect(() => { latestOnToken.current = onToken; });

    useImperativeHandle(ref, () => ({
        reset() {
            latestOnToken.current('');
            if (widgetId.current) window.turnstile?.reset(widgetId.current);
        },
    }), []);

    useEffect(() => {
        let active = true;
        setFailed(false);

        loadTurnstile().then((turnstile) => {
            if (!active || !container.current) return;
            widgetId.current = turnstile.render(container.current, {
                sitekey: siteKey,
                language: 'id',
                theme: 'light',
                size: 'flexible',
                'response-field': false,
                callback: (token) => { setFailed(false); latestOnToken.current(token); },
                'expired-callback': () => latestOnToken.current(''),
                'timeout-callback': () => latestOnToken.current(''),
                'error-callback': (code) => {
                    console.error(`Turnstile error ${code}`);
                    latestOnToken.current('');
                    setFailed(true);
                },
            });
        }).catch(() => { if (active) setFailed(true); });

        return () => {
            active = false;
            if (widgetId.current) window.turnstile?.remove(widgetId.current);
            widgetId.current = undefined;
        };
    }, [siteKey, attempt]);

    return <>
        <div ref={container} className="min-h-[65px]" />
        {failed && <p role="alert" className="mt-2 text-sm text-red-700">Verifikasi keamanan gagal dimuat. Periksa koneksi Anda, lalu <button type="button" onClick={() => { onToken(''); setAttempt(attempt + 1); }} className="font-semibold underline">coba lagi</button>.</p>}
    </>;
}
