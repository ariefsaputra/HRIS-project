<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Announcement;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AnnouncementRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('manage-announcements') ?? false;
    }

    /**
     * Times are local to the company timezone, so clients never choose the offset.
     *
     * @return array<string, array<int, ValidationRule|string>>
     */
    public function rules(): array
    {
        return [
            'type' => ['required', Rule::in(Announcement::TYPES)],
            'title' => ['required', 'string', 'max:150'],
            'body' => ['required', 'string', 'max:5000'],
            'location' => ['nullable', 'string', 'max:255'],
            'starts_at' => ['nullable', 'required_if:type,meeting,visit', 'date_format:Y-m-d\TH:i'],
            'ends_at' => ['nullable', 'date_format:Y-m-d\TH:i', 'prohibited_if:starts_at,null', 'after:starts_at'],
            'remind_minutes_before' => ['nullable', 'integer', 'prohibited_if:starts_at,null', Rule::in(Announcement::REMINDER_MINUTES)],
            'audience' => ['required', Rule::in([Announcement::AUDIENCE_ALL, Announcement::AUDIENCE_SELECTED])],
            'employee_ids' => ['required_if:audience,selected', 'prohibited_if:audience,all', 'list', 'max:1000'],
            'employee_ids.*' => ['required', 'uuid', 'distinct'],
            'tenant_id' => ['prohibited'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'type.*' => 'Pilih jenis pesan.',
            'title.*' => 'Isi judul, maksimal 150 karakter.',
            'body.*' => 'Isi pesan, maksimal 5.000 karakter.',
            'location.*' => 'Lokasi maksimal 255 karakter.',
            'starts_at.*' => 'Isi tanggal dan jam mulai.',
            'ends_at.prohibited_if' => 'Isi waktu mulai lebih dulu.',
            'ends_at.*' => 'Waktu selesai harus setelah waktu mulai.',
            'remind_minutes_before.*' => 'Pengingat memerlukan waktu mulai.',
            'audience.*' => 'Pilih penerima pesan.',
            'employee_ids.max' => 'Pilih paling banyak 1.000 karyawan, atau kirim ke semua karyawan.',
            'employee_ids.*' => 'Pilih minimal satu karyawan.',
        ];
    }
}
