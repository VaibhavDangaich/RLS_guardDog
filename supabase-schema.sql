-- RLS Guard Dog - School Progress Tracker Database Schema
-- This file contains the complete database setup for the project

-- Enable RLS on auth.users (if not already enabled)
ALTER TABLE auth.users ENABLE ROW LEVEL SECURITY;

-- Create profiles table to store user roles and additional info
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    email TEXT,
    role TEXT CHECK (role IN ('student', 'teacher', 'head_teacher')) NOT NULL,
    school_id UUID,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create classroom table
CREATE TABLE IF NOT EXISTS public.classroom (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    name TEXT NOT NULL,
    teacher_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    school_id UUID NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create progress table
CREATE TABLE IF NOT EXISTS public.progress (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    student_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    class_id UUID REFERENCES public.classroom(id) ON DELETE CASCADE NOT NULL,
    score INTEGER CHECK (score >= 0 AND score <= 100) NOT NULL,
    school_id UUID NOT NULL,
    subject TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(student_id, class_id, subject)
);

-- Enable Row Level Security on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classroom ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.progress ENABLE ROW LEVEL SECURITY;

-- RLS Policies for profiles table
-- Users can read their own profile
CREATE POLICY "Users can view own profile" ON public.profiles
    FOR SELECT USING (auth.uid() = id);

-- Users can update their own profile (but not role - that should be admin only)
CREATE POLICY "Users can update own profile" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);

-- Head teachers can view all profiles in their school
CREATE POLICY "Head teachers can view school profiles" ON public.profiles
    FOR SELECT USING (
        auth.uid() IN (
            SELECT id FROM public.profiles 
            WHERE role = 'head_teacher' AND school_id = profiles.school_id
        )
    );

-- Teachers can view profiles of students in their classes
CREATE POLICY "Teachers can view student profiles" ON public.profiles
    FOR SELECT USING (
        auth.uid() IN (
            SELECT teacher_id FROM public.classroom 
            WHERE id IN (
                SELECT class_id FROM public.progress 
                WHERE student_id = profiles.id
            )
        )
    );

-- RLS Policies for classroom table
-- Teachers can read their own classrooms
CREATE POLICY "Teachers can view own classrooms" ON public.classroom
    FOR SELECT USING (auth.uid() = teacher_id);

-- Teachers can update their own classrooms
CREATE POLICY "Teachers can update own classrooms" ON public.classroom
    FOR UPDATE USING (auth.uid() = teacher_id);

-- Head teachers can view all classrooms in their school
CREATE POLICY "Head teachers can view school classrooms" ON public.classroom
    FOR SELECT USING (
        auth.uid() IN (
            SELECT id FROM public.profiles 
            WHERE role = 'head_teacher' AND school_id = classroom.school_id
        )
    );

-- Students can view classrooms they are enrolled in
CREATE POLICY "Students can view enrolled classrooms" ON public.classroom
    FOR SELECT USING (
        auth.uid() IN (
            SELECT student_id FROM public.progress 
            WHERE class_id = classroom.id
        )
    );

-- RLS Policies for progress table
-- Students can read their own progress
CREATE POLICY "Students can view own progress" ON public.progress
    FOR SELECT USING (auth.uid() = student_id);

-- Students can insert their own progress (for self-reporting)
CREATE POLICY "Students can insert own progress" ON public.progress
    FOR INSERT WITH CHECK (auth.uid() = student_id);

-- Students can update their own progress
CREATE POLICY "Students can update own progress" ON public.progress
    FOR UPDATE USING (auth.uid() = student_id);

-- Teachers can read progress for students in their classes
CREATE POLICY "Teachers can view class progress" ON public.progress
    FOR SELECT USING (
        auth.uid() IN (
            SELECT teacher_id FROM public.classroom 
            WHERE id = progress.class_id
        )
    );

-- Teachers can insert progress for students in their classes
CREATE POLICY "Teachers can insert class progress" ON public.progress
    FOR INSERT WITH CHECK (
        auth.uid() IN (
            SELECT teacher_id FROM public.classroom 
            WHERE id = progress.class_id
        )
    );

-- Teachers can update progress for students in their classes
CREATE POLICY "Teachers can update class progress" ON public.progress
    FOR UPDATE USING (
        auth.uid() IN (
            SELECT teacher_id FROM public.classroom 
            WHERE id = progress.class_id
        )
    );

-- Head teachers can read all progress in their school
CREATE POLICY "Head teachers can view school progress" ON public.progress
    FOR SELECT USING (
        auth.uid() IN (
            SELECT id FROM public.profiles 
            WHERE role = 'head_teacher' AND school_id = progress.school_id
        )
    );

-- Head teachers can insert progress for any student in their school
CREATE POLICY "Head teachers can insert school progress" ON public.progress
    FOR INSERT WITH CHECK (
        auth.uid() IN (
            SELECT id FROM public.profiles 
            WHERE role = 'head_teacher' AND school_id = progress.school_id
        )
    );

-- Head teachers can update progress for any student in their school
CREATE POLICY "Head teachers can update school progress" ON public.progress
    FOR UPDATE USING (
        auth.uid() IN (
            SELECT id FROM public.profiles 
            WHERE role = 'head_teacher' AND school_id = progress.school_id
        )
    );

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_school_id ON public.profiles(school_id);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_classroom_teacher_id ON public.classroom(teacher_id);
CREATE INDEX IF NOT EXISTS idx_classroom_school_id ON public.classroom(school_id);
CREATE INDEX IF NOT EXISTS idx_progress_student_id ON public.progress(student_id);
CREATE INDEX IF NOT EXISTS idx_progress_class_id ON public.progress(class_id);
CREATE INDEX IF NOT EXISTS idx_progress_school_id ON public.progress(school_id);

-- Create a function to automatically create a profile when a user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, role, school_id)
    VALUES (NEW.id, NEW.email, 'student', gen_random_uuid());
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create trigger to automatically create profile on user signup
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Grant necessary permissions
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON public.profiles TO authenticated;
GRANT ALL ON public.classroom TO authenticated;
GRANT ALL ON public.progress TO authenticated;
