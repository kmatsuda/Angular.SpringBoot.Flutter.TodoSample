import { Routes } from '@angular/router';
import { authGuard, guestGuard } from './auth/auth.guards';

export const routes: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'todos' },
  {
    path: 'signin',
    title: 'サインイン',
    canActivate: [guestGuard],
    loadComponent: () => import('./pages/signin/signin-page').then((m) => m.SignInPage),
  },
  {
    path: 'signup',
    title: '新規ユーザー登録',
    canActivate: [guestGuard],
    loadComponent: () => import('./pages/signup/signup-page').then((m) => m.SignUpPage),
  },
  {
    path: 'forgot-password',
    title: 'パスワードの再設定',
    canActivate: [guestGuard],
    loadComponent: () => import('./pages/forgot-password/forgot-password-page').then((m) => m.ForgotPasswordPage),
  },
  {
    // メール内の URL から開く
    path: 'reset-password',
    title: '新しいパスワードの設定',
    loadComponent: () => import('./pages/reset-password/reset-password-page').then((m) => m.ResetPasswordPage),
  },
  {
    // メール内の URL から開くので、サインインしていなくても開ける
    path: 'confirm-email',
    title: 'メールアドレス変更の確認',
    loadComponent: () => import('./pages/confirm-email/confirm-email-page').then((m) => m.ConfirmEmailPage),
  },
  {
    path: 'todos',
    title: 'TODO 管理',
    canActivate: [authGuard],
    loadComponent: () => import('./pages/todos/todos-page').then((m) => m.TodosPage),
  },
  {
    path: 'password',
    title: 'パスワード変更',
    canActivate: [authGuard],
    loadComponent: () => import('./pages/change-password/change-password-page').then((m) => m.ChangePasswordPage),
  },
  {
    path: 'account',
    title: 'アカウント設定',
    canActivate: [authGuard],
    loadComponent: () => import('./pages/account/account-page').then((m) => m.AccountPage),
  },
  { path: '**', redirectTo: 'todos' },
];
