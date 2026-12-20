-- ============================================================================
-- Bắp Bơ TV - Bảng Đồng Bộ Đám Mây Siêu Nhẹ (Mã Hóa Đầu-Cuối AES-256-GCM)
-- Dán đoạn SQL này vào Supabase -> SQL Editor -> Run (chỉ cần chạy 1 lần duy nhất)
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.bapbotv_family_sync (
    room_id TEXT PRIMARY KEY,
    revision BIGINT NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_by_device_id TEXT NOT NULL,
    updated_by_device_name TEXT NOT NULL,
    encrypted_payload TEXT NOT NULL
);

-- Bật Row-Level Security (dữ liệu đã được mã hóa AES-256-GCM bằng Mã Gia Đình trên máy trước khi gửi)
ALTER TABLE public.bapbotv_family_sync ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS bapbotv_sync_select ON public.bapbotv_family_sync;
CREATE POLICY bapbotv_sync_select
    ON public.bapbotv_family_sync
    FOR SELECT TO anon, authenticated
    USING (room_id ~ '^[0-9a-f]{64}$');

DROP POLICY IF EXISTS bapbotv_sync_insert ON public.bapbotv_family_sync;
CREATE POLICY bapbotv_sync_insert
    ON public.bapbotv_family_sync
    FOR INSERT TO anon, authenticated
    WITH CHECK (room_id ~ '^[0-9a-f]{64}$' AND char_length(updated_by_device_id) <= 128 AND char_length(updated_by_device_name) <= 128 AND char_length(encrypted_payload) < 2097152);

DROP POLICY IF EXISTS bapbotv_sync_update ON public.bapbotv_family_sync;
CREATE POLICY bapbotv_sync_update
    ON public.bapbotv_family_sync
    FOR UPDATE TO anon, authenticated
    USING (room_id ~ '^[0-9a-f]{64}$')
    WITH CHECK (room_id ~ '^[0-9a-f]{64}$' AND char_length(updated_by_device_id) <= 128 AND char_length(updated_by_device_name) <= 128 AND char_length(encrypted_payload) < 2097152);
