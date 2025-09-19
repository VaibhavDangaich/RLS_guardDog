import { createServerClient } from '@supabase/ssr'
import { NextResponse } from 'next/server'

export async function middleware(req) {
  const res = NextResponse.next()
  
  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
    {
      cookies: {
        get(name) {
          return req.cookies.get(name)?.value
        },
        set(name, value, options) {
          req.cookies.set({
            name,
            value,
            ...options,
          })
          res = NextResponse.next({
            request: {
              headers: req.headers,
            },
          })
          res.cookies.set({
            name,
            value,
            ...options,
          })
        },
        remove(name, options) {
          req.cookies.set({
            name,
            value: '',
            ...options,
          })
          res = NextResponse.next({
            request: {
              headers: req.headers,
            },
          })
          res.cookies.set({
            name,
            value: '',
            ...options,
          })
        },
      },
    }
  )

  // Refresh session if expired
  const { data: { session } } = await supabase.auth.getSession()

  // Define protected routes and their required roles
  const protectedRoutes = {
    '/student': ['student', 'teacher', 'head_teacher'],
    '/teacher': ['teacher', 'head_teacher'],
    '/headteacher': ['head_teacher']
  }

  const pathname = req.nextUrl.pathname

  // Check if the current path is a protected route
  const requiredRoles = protectedRoutes[pathname]
  
  if (requiredRoles && !session) {
    // Redirect to login if not authenticated
    return NextResponse.redirect(new URL('/login', req.url))
  }

  if (requiredRoles && session) {
    // Get user profile to check role
    const { data: profile } = await supabase
      .from('profiles')
      .select('role')
      .eq('id', session.user.id)
      .single()

    if (!profile || !requiredRoles.includes(profile.role)) {
      // Redirect to unauthorized page or dashboard
      return NextResponse.redirect(new URL('/unauthorized', req.url))
    }
  }

  return res
}

export const config = {
  matcher: [
    '/student/:path*',
    '/teacher/:path*',
    '/headteacher/:path*'
  ]
}
