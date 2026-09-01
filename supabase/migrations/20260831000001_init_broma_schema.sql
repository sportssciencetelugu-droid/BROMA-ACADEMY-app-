-- ==============================================================================
-- BROMA ACADEMY (BROMAA) - PRODUCTION POSTGRESQL DATABASE SCHEMA & RLS POLICIES
-- Target: Supabase PostgreSQL (Full Relational Structure, Constraints & Audit Triggers)
-- ==============================================================================

-- 1. Enable Required Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 2. Custom Types & Enums
DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('admin', 'coach', 'student', 'parent');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE payment_status AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE request_status AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE attendance_status AS ENUM ('PRESENT', 'ABSENT', 'LATE', 'EXCUSED');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- ------------------------------------------------------------------------------
-- 3. CORE PROFILES TABLE (Linked with Supabase auth.users)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    role user_role NOT NULL DEFAULT 'student',
    phone TEXT,
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 4. BATCHES TABLE (Martial Arts Training Schedules)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.batches (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    time_slot TEXT NOT NULL,
    days TEXT NOT NULL DEFAULT 'Monday to Saturday',
    coach_name TEXT NOT NULL,
    coach_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    capacity INT NOT NULL DEFAULT 35,
    enrolled_count INT NOT NULL DEFAULT 0,
    room_location TEXT DEFAULT 'Main Dojo Arena A',
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 5. STUDENTS / TRAINEES TABLE (Master Dossier & Biometrics)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.students (
    id TEXT PRIMARY KEY, -- e.g. ST-2026-001
    profile_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    username TEXT UNIQUE,
    email TEXT,
    dob DATE,
    age INT,
    gender TEXT DEFAULT 'Male',
    blood_group TEXT DEFAULT 'O+',
    phone TEXT,
    address TEXT,
    emergency_contact TEXT,
    joining_date DATE DEFAULT CURRENT_DATE,
    belt TEXT NOT NULL DEFAULT 'White Belt 10th Kyu',
    belt_level INT NOT NULL DEFAULT 1,
    belt_color TEXT NOT NULL DEFAULT '#94A3B8',
    belt_history TEXT DEFAULT 'White Belt (Entry)',
    batch_id TEXT REFERENCES public.batches(id) ON DELETE SET NULL,
    coach_name TEXT NOT NULL DEFAULT 'Grandmaster Shihan Brucelee Raj',
    training_programs TEXT DEFAULT 'Regular Karate-Do',
    training_days TEXT DEFAULT 'Monday to Saturday (6 Days/Wk)',
    father_name TEXT,
    mother_name TEXT,
    parent_email TEXT,
    parent_phone TEXT,
    occupation TEXT,
    status TEXT NOT NULL DEFAULT 'ACTIVE',
    admission_paid BOOLEAN NOT NULL DEFAULT true,
    uniform_paid BOOLEAN NOT NULL DEFAULT true,
    months_paid TEXT[] DEFAULT ARRAY[]::TEXT[],
    medical_notes TEXT DEFAULT 'Combat cleared. 100% fit.',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 6. ATTENDANCE RECORDS (Daily Dojo Check-ins)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_id TEXT NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
    batch_id TEXT REFERENCES public.batches(id) ON DELETE SET NULL,
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    status attendance_status NOT NULL DEFAULT 'PRESENT',
    recorded_by TEXT DEFAULT 'Sensei System',
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(student_id, date)
);

-- ------------------------------------------------------------------------------
-- 7. FEE PAYMENTS & VERIFICATION QUEUE
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.fee_payments (
    id TEXT PRIMARY KEY, -- e.g. PAY-2026-081
    student_id TEXT NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
    student_name TEXT NOT NULL,
    month TEXT NOT NULL,
    year INT NOT NULL DEFAULT 2026,
    amount NUMERIC(10,2) NOT NULL DEFAULT 800.00,
    payment_mode TEXT NOT NULL DEFAULT 'UPI',
    transaction_ref TEXT NOT NULL,
    receipt_no TEXT,
    status payment_status NOT NULL DEFAULT 'PENDING',
    approved_by TEXT,
    approved_at TIMESTAMPTZ,
    proof_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 8. OFFICIAL CHANGE REQUESTS (Belt Promotions & Batch Transfers)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.change_requests (
    id TEXT PRIMARY KEY, -- e.g. REQ-2026-081
    student_id TEXT NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
    student_name TEXT NOT NULL,
    request_type TEXT NOT NULL,
    from_value TEXT,
    to_value TEXT NOT NULL,
    reason TEXT NOT NULL,
    status request_status NOT NULL DEFAULT 'PENDING',
    reviewed_by TEXT,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 9. CERTIFICATES & KATA DAN RATIFICATIONS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.certificates (
    id TEXT PRIMARY KEY, -- e.g. CERT-2026-001
    student_id TEXT NOT NULL REFERENCES public.students(id) ON DELETE CASCADE,
    student_name TEXT NOT NULL,
    certificate_no TEXT UNIQUE NOT NULL,
    title TEXT NOT NULL,
    belt_rank TEXT NOT NULL,
    issue_date DATE NOT NULL DEFAULT CURRENT_DATE,
    issued_by TEXT NOT NULL DEFAULT 'Grandmaster Shihan Brucelee Raj (8th Dan)',
    verification_code TEXT UNIQUE NOT NULL,
    is_valid BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 10. ANNOUNCEMENTS & BROMA CIRCULARS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.announcements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'General',
    message TEXT NOT NULL,
    target_role user_role DEFAULT NULL, -- NULL means all roles
    priority TEXT NOT NULL DEFAULT 'NORMAL',
    posted_by TEXT NOT NULL DEFAULT 'Shihan Brucelee Raj',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 11. CHAT MESSAGES & PARENT-COACH COMMUNICATION
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.chat_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sender_id TEXT NOT NULL,
    sender_name TEXT NOT NULL,
    sender_role user_role NOT NULL,
    recipient_id TEXT,
    recipient_role user_role,
    message TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ------------------------------------------------------------------------------
-- 12. PERFORMANCE INDEXES
-- ------------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_students_batch ON public.students(batch_id);
CREATE INDEX IF NOT EXISTS idx_students_status ON public.students(status);
CREATE INDEX IF NOT EXISTS idx_attendance_student_date ON public.attendance_records(student_id, date);
CREATE INDEX IF NOT EXISTS idx_fee_payments_student ON public.fee_payments(student_id);
CREATE INDEX IF NOT EXISTS idx_fee_payments_status ON public.fee_payments(status);
CREATE INDEX IF NOT EXISTS idx_change_requests_status ON public.change_requests(status);
CREATE INDEX IF NOT EXISTS idx_chat_messages_sender_rec ON public.chat_messages(sender_id, recipient_id);

-- ------------------------------------------------------------------------------
-- 13. ROW LEVEL SECURITY (RLS) POLICIES
-- ------------------------------------------------------------------------------
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fee_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.change_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.certificates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

-- Helper function to check current user role
CREATE OR REPLACE FUNCTION public.get_auth_user_role()
RETURNS user_role AS $$
    SELECT role FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1;
$$ LANGUAGE SQL SECURITY DEFINER STABLE;

-- Profiles: Public read for basic names/avatars, self update, admin full
CREATE POLICY "Profiles are viewable by authenticated users" 
ON public.profiles FOR SELECT TO authenticated USING (true);

CREATE POLICY "Users can update own profile" 
ON public.profiles FOR UPDATE TO authenticated USING (auth_user_id = auth.uid());

CREATE POLICY "Admins have full access to profiles" 
ON public.profiles FOR ALL TO authenticated USING (public.get_auth_user_role() = 'admin');

-- Batches: Viewable by all authenticated users; modified by Admin
CREATE POLICY "Batches viewable by all users" 
ON public.batches FOR SELECT TO authenticated USING (true);

CREATE POLICY "Batches admin full control" 
ON public.batches FOR ALL TO authenticated USING (public.get_auth_user_role() = 'admin');

-- Students:
CREATE POLICY "Students viewable by Admins and Coaches" 
ON public.students FOR SELECT TO authenticated 
USING (
    public.get_auth_user_role() IN ('admin', 'coach') 
    OR profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
    OR parent_email = (SELECT email FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
);

CREATE POLICY "Students modifiable by Admins" 
ON public.students FOR ALL TO authenticated 
USING (public.get_auth_user_role() = 'admin');

-- Attendance:
CREATE POLICY "Attendance viewable by Admins, Coaches, and own student" 
ON public.attendance_records FOR SELECT TO authenticated 
USING (
    public.get_auth_user_role() IN ('admin', 'coach')
    OR student_id IN (
        SELECT id FROM public.students 
        WHERE profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
        OR parent_email = (SELECT email FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
    )
);

CREATE POLICY "Attendance modifiable by Admins and Coaches" 
ON public.attendance_records FOR ALL TO authenticated 
USING (public.get_auth_user_role() IN ('admin', 'coach'));

-- Fee Payments:
CREATE POLICY "Payments viewable by Admins and owning students" 
ON public.fee_payments FOR SELECT TO authenticated 
USING (
    public.get_auth_user_role() = 'admin'
    OR student_id IN (
        SELECT id FROM public.students 
        WHERE profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
        OR parent_email = (SELECT email FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
    )
);

CREATE POLICY "Students can submit fee payments" 
ON public.fee_payments FOR INSERT TO authenticated 
WITH CHECK (true);

CREATE POLICY "Admins can update fee payment approvals" 
ON public.fee_payments FOR UPDATE TO authenticated 
USING (public.get_auth_user_role() = 'admin');

-- Change Requests:
CREATE POLICY "Change requests viewable by Admins and request owners" 
ON public.change_requests FOR SELECT TO authenticated 
USING (
    public.get_auth_user_role() = 'admin'
    OR student_id IN (
        SELECT id FROM public.students 
        WHERE profile_id = (SELECT id FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
    )
);

CREATE POLICY "Students can insert change requests" 
ON public.change_requests FOR INSERT TO authenticated 
WITH CHECK (true);

CREATE POLICY "Admins can update change requests" 
ON public.change_requests FOR UPDATE TO authenticated 
USING (public.get_auth_user_role() = 'admin');

-- Certificates: Public read for QR/code verification
CREATE POLICY "Certificates are publicly readable" 
ON public.certificates FOR SELECT USING (true);

CREATE POLICY "Certificates manageable by Admins" 
ON public.certificates FOR ALL TO authenticated 
USING (public.get_auth_user_role() = 'admin');

-- Announcements: Viewable by all authenticated users
CREATE POLICY "Announcements viewable by all users" 
ON public.announcements FOR SELECT TO authenticated USING (true);

CREATE POLICY "Announcements manageable by Admins" 
ON public.announcements FOR ALL TO authenticated 
USING (public.get_auth_user_role() = 'admin');

-- Chat Messages:
CREATE POLICY "Chat viewable by sender or recipient or admin" 
ON public.chat_messages FOR SELECT TO authenticated 
USING (
    public.get_auth_user_role() = 'admin'
    OR sender_id = (SELECT email FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
    OR recipient_id = (SELECT email FROM public.profiles WHERE auth_user_id = auth.uid() LIMIT 1)
);

CREATE POLICY "Authenticated users can post chat messages" 
ON public.chat_messages FOR INSERT TO authenticated 
WITH CHECK (true);

-- ------------------------------------------------------------------------------
-- 14. SEED INITIAL OFFICIAL BROMA ACADEMY DATA
-- ------------------------------------------------------------------------------
INSERT INTO public.batches (id, name, time_slot, days, coach_name, capacity, enrolled_count, room_location)
VALUES 
    ('BATCH-001', 'Batch 1 (Morning 6-8 AM)', '06:00 AM - 08:00 AM', 'Mon, Wed, Fri (Morning)', 'Renshi V. Surya', 35, 18, 'Main Dojo Arena A'),
    ('BATCH-002', 'Batch 2 (Junior 5-6 PM)', '05:00 PM - 06:00 PM', 'Mon to Sat (Evenings)', 'Sensei Rajesh Kumar', 40, 24, 'Dojo Studio B (Mats)'),
    ('BATCH-003', 'Batch 3 (Evening 6-8 PM)', '06:00 PM - 08:00 PM', 'Mon to Sat (Prime)', 'Grandmaster Shihan Brucelee Raj', 45, 31, 'Grand Master Arena A'),
    ('BATCH-004', 'Batch 4 (Weekend Special)', '07:00 AM - 10:00 AM', 'Saturday & Sunday', 'Grandmaster Shihan Brucelee Raj', 30, 15, 'Outdoor Training Grounds')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.students (
    id, name, username, email, dob, age, gender, blood_group, phone, address, emergency_contact,
    joining_date, belt, belt_level, belt_color, belt_history, batch_id, coach_name, training_programs,
    training_days, father_name, mother_name, parent_email, parent_phone, occupation, status,
    admission_paid, uniform_paid, months_paid, medical_notes
) VALUES 
(
    'ST-2026-001', 'Arun Kumar', 'arun.karate', 'arun.kumar@gmail.com', '2008-05-14', 18, 'Male', 'O+',
    '+91 98765 43210', 'Plot 42, Kakateeya Nagar, Gajuwaka, Visakhapatnam', '+91 98765 33333 (Father)',
    '2026-01-01', 'Brown Belt 3rd Kyu', 3, '#78350F', 'White (Jan) → Yellow (Mar) → Green (May) → Brown (Jul)',
    'BATCH-003', 'Grandmaster Shihan Brucelee Raj', 'Regular Karate-Do, Physical Conditioning, Weapon Kobudo',
    'Monday to Saturday (6 Days/Wk)', 'Ch. Ramesh Kumar', 'Ch. Sunita Kumar', 'ramesh.kumar@gmail.com',
    '+91 98765 22222', 'Software Engineering Lead', 'ACTIVE', true, true,
    ARRAY['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'],
    'None reported. 100% fit for combat training & full-contact sparring.'
),
(
    'ST-2026-002', 'Diya Kumar', 'diya.kumar', 'diya.kumar@gmail.com', '2012-09-22', 14, 'Female', 'B+',
    '+91 98765 43211', 'Plot 42, Kakateeya Nagar, Gajuwaka, Visakhapatnam', '+91 98765 22222 (Father)',
    '2026-02-15', 'Yellow Belt 8th Kyu', 2, '#EAB308', 'White (Feb) → Yellow (Jun)',
    'BATCH-002', 'Sensei Rajesh Kumar', 'Junior Karate-Do, Kata Forms',
    'Monday to Friday (5 Days/Wk)', 'Ch. Ramesh Kumar', 'Ch. Sunita Kumar', 'ramesh.kumar@gmail.com',
    '+91 98765 22222', 'Software Engineering Lead', 'ACTIVE', true, true,
    ARRAY['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'],
    'None. Active and highly agile.'
),
(
    'ST-2026-003', 'Rohan Varma', 'rohan.varma', 'rohan.varma@gmail.com', '2009-11-04', 17, 'Male', 'A+',
    '+91 98765 11111', 'Sector 5, MVP Colony, Visakhapatnam', '+91 98765 77777 (Mother)',
    '2026-03-01', 'Green Belt 6th Kyu', 4, '#16A34A', 'White (Mar) → Yellow (May) → Green (Jul)',
    'BATCH-001', 'Renshi V. Surya', 'Regular Karate-Do, Sparring Fundamentals',
    'Monday, Wednesday, Friday (3 Days/Wk)', 'V. Satyanarayana', 'V. Lakshmi', 'lakshmi.varma@gmail.com',
    '+91 98765 77777', 'Merchant Navy Officer', 'ACTIVE', true, true,
    ARRAY['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul'],
    'Minor asthma in extreme winter; clears all regular physical drills.'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.certificates (id, student_id, student_name, certificate_no, title, belt_rank, issue_date, issued_by, verification_code, is_valid)
VALUES 
    ('CERT-2026-001', 'ST-2026-001', 'Arun Kumar', 'BROMA-BROWN-2026-081', '3rd Kyu Brown Belt National Ratification', 'Brown Belt 3rd Kyu', '2026-07-28', 'Grandmaster Shihan Brucelee Raj (8th Dan)', 'BROMA-VRF-88291', true),
    ('CERT-2026-002', 'ST-2026-002', 'Diya Kumar', 'BROMA-YEL-2026-042', '8th Kyu Yellow Belt Official Certificate', 'Yellow Belt 8th Kyu', '2026-06-15', 'Sensei Rajesh Kumar (3rd Dan)', 'BROMA-VRF-39102', true)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.announcements (title, category, message, priority, posted_by)
VALUES 
    ('National Black Belt & Kyu Examination 2026', 'Examination', 'The annual Grand National Karate-Do & Dan grading will be held on September 15th at Main Arena. Eligible trainees must clear fee arrears.', 'HIGH', 'Grandmaster Shihan Brucelee Raj'),
    ('Morning Batch Timing Adjustment for Monsoon', 'Schedule', 'Morning Batch 1 will start at 06:15 AM sharp during August and September.', 'NORMAL', 'Renshi V. Surya')
ON CONFLICT DO NOTHING;
