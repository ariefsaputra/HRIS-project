import { router, useForm } from '@inertiajs/react';
import { FilesIcon } from '@phosphor-icons/react/Files';
import { SignatureIcon } from '@phosphor-icons/react/Signature';
import { useRef, useState, type FormEvent } from 'react';
import { formatDate } from '../../PortalApprovals';
import { Errors, inputClass, labelClass, primaryClass, quietClass } from '../../PortalForm';
import { panelClass } from '../../PortalLayout';
import { SectionHeading, StatusBadge } from '../../PortalPreview';

type Contract = { id: string; contract_number: string; contract_type: string; status: string; notes: string | null; start_date: string; end_date: string | null; update_url: string | null };

export type EmployeeFilesProps = {
    files: {
        contracts: Contract[];
        contract_url: string | null;
        documents: { id: string; document_type: string; title: string; original_filename: string; size_bytes: number; shared_with_employee: boolean; download_url: string | null; share_url: string | null; archive_url: string | null }[];
        document_url: string | null;
    };
};

export const contractTypes: Record<string, string> = { permanent: 'Tetap', fixed_term: 'Kontrak waktu tertentu', probation: 'Masa percobaan', internship: 'Magang', freelance: 'Lepas' };
const contractStatuses: Record<string, string> = { active: 'Aktif', completed: 'Selesai', terminated: 'Dihentikan' };
const documentTypes: Record<string, string> = { employment_contract: 'Kontrak kerja', identity: 'Identitas', certificate: 'Sertifikat', supporting: 'Pendukung', other: 'Lainnya' };

function ContractForm({ contract, url, onDone }: { contract: Contract | null; url: string; onDone: () => void }) {
    const form = useForm({
        contract_number: contract?.contract_number ?? '', contract_type: contract?.contract_type ?? 'permanent', start_date: contract?.start_date ?? '',
        end_date: contract?.end_date ?? '', status: contract?.status ?? 'active', notes: contract?.notes ?? '',
    });

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        form.transform((data) => ({ ...data, end_date: data.end_date || null, notes: data.notes || null }));
        const options = { preserveScroll: true, onSuccess: onDone };
        if (contract) form.patch(url, options);
        else form.post(url, options);
    }

    return <form onSubmit={submit} className="mt-3 rounded-xl bg-[#f8faf8] p-4">
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            <label className={labelClass}>Nomor kontrak *<input required maxLength={80} pattern="[A-Za-z0-9._\/\-]+" value={form.data.contract_number} onChange={(event) => form.setData('contract_number', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Jenis<select value={form.data.contract_type} onChange={(event) => form.setData('contract_type', event.target.value)} className={inputClass}>{Object.entries(contractTypes).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>
            <label className={labelClass}>Status<select value={form.data.status} onChange={(event) => form.setData('status', event.target.value)} className={inputClass}>{Object.entries(contractStatuses).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>
            <label className={labelClass}>Mulai *<input type="date" required value={form.data.start_date} onChange={(event) => form.setData('start_date', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Berakhir<input type="date" min={form.data.start_date} value={form.data.end_date} onChange={(event) => form.setData('end_date', event.target.value)} className={inputClass} /></label>
            <label className={labelClass}>Catatan internal<input maxLength={10000} value={form.data.notes} onChange={(event) => form.setData('notes', event.target.value)} className={inputClass} /></label>
        </div>
        <Errors errors={form.errors} />
        <div className="mt-4 flex gap-3"><button type="submit" disabled={form.processing} className={primaryClass}>Simpan</button><button type="button" onClick={onDone} className={quietClass}>Batal</button></div>
    </form>;
}

export default function EmployeeFiles({ files }: EmployeeFilesProps) {
    const [editing, setEditing] = useState<string | null>(null);
    const [actionError, setActionError] = useState('');
    const fileInput = useRef<HTMLInputElement>(null);
    const upload = useForm<{ document_type: string; title: string; shared_with_employee: boolean; file: File | null }>({ document_type: 'employment_contract', title: '', shared_with_employee: false, file: null });
    const actionOptions = { preserveScroll: true, onStart: () => setActionError(''), onError: () => setActionError('Perubahan dokumen tidak tersimpan. Muat ulang halaman.') };

    function submit(event: FormEvent<HTMLFormElement>) {
        event.preventDefault();
        if (!files.document_url) return;
        upload.post(files.document_url, { preserveScroll: true, onSuccess: () => { upload.reset(); if (fileInput.current) fileInput.current.value = ''; } });
    }

    return <>
        <section className={`${panelClass} mt-5`} aria-labelledby="contracts-title">
            <SectionHeading id="contracts-title" icon={SignatureIcon} title="Kontrak Kerja" description="Riwayat kontrak beserta masa berlakunya.">{files.contract_url && editing !== 'new' && <button type="button" onClick={() => setEditing('new')} className={quietClass}>Tambah kontrak</button>}</SectionHeading>
            {editing === 'new' && files.contract_url && <ContractForm contract={null} url={files.contract_url} onDone={() => setEditing(null)} />}
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{files.contracts.map((contract) => <li key={contract.id} className="py-3 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-3"><div><p className="font-semibold text-[#385a49]">{contract.contract_number} <span className="font-normal text-[#8a9990]">· {contractTypes[contract.contract_type] ?? contract.contract_type}</span></p><p className="mt-1 text-[#8a9990]">{formatDate(contract.start_date)} – {contract.end_date ? formatDate(contract.end_date) : 'tanpa batas waktu'}{contract.notes && ` · ${contract.notes}`}</p></div>
                    <div className="flex items-center gap-2"><StatusBadge tone={contract.status === 'active' ? 'green' : 'neutral'}>{contractStatuses[contract.status] ?? contract.status}</StatusBadge>{contract.update_url && <button type="button" onClick={() => setEditing(contract.id)} className={quietClass}>Ubah</button>}</div></div>
                {editing === contract.id && contract.update_url && <ContractForm contract={contract} url={contract.update_url} onDone={() => setEditing(null)} />}
            </li>)}{files.contracts.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada kontrak.</li>}</ul>
        </section>

        <section className={`${panelClass} mt-5`} aria-labelledby="documents-title">
            <SectionHeading id="documents-title" icon={FilesIcon} title="Dokumen" description="Karyawan hanya melihat dokumen yang dibagikan." />
            <ul className="mt-3 divide-y divide-[#f0f3ef]">{files.documents.map((document) => <li key={document.id} className="flex flex-wrap items-center justify-between gap-3 py-3 text-xs">
                <div className="min-w-0"><p className="font-semibold text-[#385a49]">{document.title}</p><p className="mt-1 break-all text-[#8a9990]">{documentTypes[document.document_type] ?? document.document_type} · {document.original_filename} · {Math.max(1, Math.round(document.size_bytes / 1024)).toLocaleString('id-ID')} KB</p></div>
                <div className="flex flex-wrap items-center gap-4"><StatusBadge tone={document.shared_with_employee ? 'green' : 'neutral'}>{document.shared_with_employee ? 'Dibagikan' : 'Internal'}</StatusBadge>
                    {document.download_url && <a href={document.download_url} className="font-semibold text-[#28744d]">Unduh</a>}
                    {document.share_url && <button type="button" onClick={() => router.put(document.share_url!, { shared_with_employee: !document.shared_with_employee }, actionOptions)} className="font-semibold text-[#28744d]">{document.shared_with_employee ? 'Batalkan berbagi' : 'Bagikan'}</button>}
                    {document.archive_url && <button type="button" onClick={() => { if (window.confirm(`Arsipkan ${document.title}? Dokumen tidak lagi tampil di sini.`)) router.delete(document.archive_url!, actionOptions); }} className="font-semibold text-[#ae514b]">Arsipkan</button>}</div>
            </li>)}{files.documents.length === 0 && <li className="py-3 text-xs text-[#8a9990]">Belum ada dokumen.</li>}</ul>
            {actionError && <p role="alert" className="mt-3 rounded-xl bg-[#fceceb] px-4 py-3 text-xs text-[#a64942]">{actionError}</p>}
            {files.document_url && <form onSubmit={submit} className="mt-3 border-t border-[#edf1ed] pt-4">
                <div className="grid gap-4 sm:grid-cols-3">
                    <label className={labelClass}>Jenis<select value={upload.data.document_type} onChange={(event) => upload.setData('document_type', event.target.value)} className={inputClass}>{Object.entries(documentTypes).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></label>
                    <label className={labelClass}>Judul *<input required maxLength={255} value={upload.data.title} onChange={(event) => upload.setData('title', event.target.value)} className={inputClass} /></label>
                    <label className={labelClass}>Berkas *<input ref={fileInput} type="file" required accept=".pdf,.jpg,.jpeg,.png,.webp,.doc,.docx" onChange={(event) => upload.setData('file', event.target.files?.[0] ?? null)} className={`${inputClass} py-2`} /></label>
                </div>
                <p className="mt-2 text-[11px] text-[#8a9990]">PDF, gambar, atau Word, paling besar 10 MB.</p>
                <label className="mt-3 flex items-center gap-2 text-xs text-[#52665a]"><input type="checkbox" checked={upload.data.shared_with_employee} onChange={(event) => upload.setData('shared_with_employee', event.target.checked)} />Bagikan ke karyawan</label>
                <Errors errors={upload.errors} />
                <button type="submit" disabled={upload.processing} className={`${primaryClass} mt-4`}>{upload.processing ? 'Mengunggah...' : 'Unggah dokumen'}</button>
            </form>}
        </section>
    </>;
}
