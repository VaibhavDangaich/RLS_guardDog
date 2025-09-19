import { supabase } from './supabase'

// Get current user with profile data
export async function getCurrentUser() {
  try {
    const { data: { user }, error } = await supabase.auth.getUser()
    
    if (error || !user) {
      return { user: null, profile: null, error }
    }

    // Get user profile with role
    const { data: profile, error: profileError } = await supabase
      .from('profiles')
      .select('*')
      .eq('id', user.id)
      .single()

    return { user, profile, error: profileError }
  } catch (error) {
    return { user: null, profile: null, error }
  }
}

// Sign up a new user
export async function signUp(email, password, role = 'student', schoolId = null) {
  try {
    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: {
        data: {
          role,
          school_id: schoolId
        }
      }
    })

    if (error) throw error

    // Update profile with role and school_id
    if (data.user) {
      const { error: profileError } = await supabase
        .from('profiles')
        .update({ 
          role,
          school_id: schoolId || data.user.id // Use user ID as school_id if not provided
        })
        .eq('id', data.user.id)

      if (profileError) {
        console.error('Profile update error:', profileError)
      }
    }

    return { data, error: null }
  } catch (error) {
    return { data: null, error }
  }
}

// Sign in a user
export async function signIn(email, password) {
  try {
    const { data, error } = await supabase.auth.signInWithPassword({
      email,
      password
    })

    return { data, error }
  } catch (error) {
    return { data: null, error }
  }
}

// Sign out a user
export async function signOut() {
  try {
    const { error } = await supabase.auth.signOut()
    return { error }
  } catch (error) {
    return { error }
  }
}

// Check if user has required role
export function hasRole(profile, requiredRole) {
  if (!profile) return false
  
  const roleHierarchy = {
    'student': 1,
    'teacher': 2,
    'head_teacher': 3
  }
  
  return roleHierarchy[profile.role] >= roleHierarchy[requiredRole]
}

// Get user's accessible school ID
export function getSchoolId(profile) {
  return profile?.school_id || null
}

// Check if user can access a specific school
export function canAccessSchool(profile, schoolId) {
  if (!profile) return false
  if (profile.role === 'head_teacher') return profile.school_id === schoolId
  return true // Students and teachers can access their own school
}
