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
    USING (true);

DROP POLICY IF EXISTS bapbotv_sync_insert ON public.bapbotv_family_sync;
CREATE POLICY bapbotv_sync_insert
    ON public.bapbotv_family_sync
    FOR INSERT TO anon, authenticated
    WITH CHECK (char_length(room_id) = 64 AND char_length(encrypted_payload) < 2097152);

DROP POLICY IF EXISTS bapbotv_sync_update ON public.bapbotv_family_sync;
CREATE POLICY bapbotv_sync_update
    ON public.bapbotv_family_sync
    FOR UPDATE TO anon, authenticated
    USING (true)
    WITH CHECK (char_length(room_id) = 64 AND char_length(encrypted_payload) < 2097152);
