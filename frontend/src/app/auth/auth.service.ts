import { HttpClient } from '@angular/common/http';
import { Injectable, inject, signal } from '@angular/core';
import { Observable, catchError, map, of, switchMap, tap } from 'rxjs';
import { User } from './auth.model';

/**
 * 認証 API（/api/auth）・アカウント API（/api/account）の呼び出しとサインイン状態の保持。
 * サインイン状態そのものはサーバーのセッション（Cookie）で管理し、ここでは表示用に覚えておく。
 */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly http = inject(HttpClient);
  private readonly baseUrl = '/api/auth';
  private readonly accountUrl = '/api/account';
  private loaded = false;

  /** サインイン中のユーザー（未サインインなら null） */
  readonly user = signal<User | null>(null);

  /** サーバーにサインイン状態を問い合わせる（初回のみ。XSRF-TOKEN Cookie もここで受け取る） */
  loadCurrentUser(force = false): Observable<User | null> {
    if (this.loaded && !force) {
      return of(this.user());
    }
    return this.http.get<User | null>(`${this.baseUrl}/me`).pipe(
      map((user) => user ?? null),
      catchError(() => of(null)),
      tap((user) => {
        this.user.set(user);
        this.loaded = true;
      }),
    );
  }

  register(email: string): Observable<{ message: string }> {
    return this.http.post<{ message: string }>(`${this.baseUrl}/register`, { email });
  }

  /** メールで届いた 6 桁の確認コードとパスワードで登録を完了する（そのままサインイン済みになる） */
  activate(email: string, code: string, password: string, passwordConfirm: string): Observable<User> {
    return this.http
      .post<User>(`${this.baseUrl}/activate`, { email, code, password, passwordConfirm })
      .pipe(tap((user) => this.signedIn(user)));
  }

  login(email: string, password: string): Observable<User> {
    return this.http
      .post<User>(`${this.baseUrl}/login`, { email, password })
      .pipe(tap((user) => this.signedIn(user)));
  }

  /** サインアウト後に /me を呼び直し、次のサインイン用の CSRF トークンを受け取っておく */
  logout(): Observable<null> {
    return this.http.post<void>(`${this.baseUrl}/logout`, null).pipe(
      tap(() => this.clear()),
      switchMap(() => this.loadCurrentUser(true)),
      map(() => null),
    );
  }

  // ---- パスワード再設定（サインイン前）

  requestPasswordReset(email: string): Observable<{ message: string }> {
    return this.http.post<{ message: string }>(`${this.baseUrl}/password-reset/request`, { email });
  }

  checkPasswordReset(token: string): Observable<{ email: string }> {
    return this.http.get<{ email: string }>(`${this.baseUrl}/password-reset/${encodeURIComponent(token)}`);
  }

  resetPassword(token: string, password: string, passwordConfirm: string): Observable<User> {
    return this.http
      .post<User>(`${this.baseUrl}/password-reset`, { token, password, passwordConfirm })
      .pipe(tap((user) => this.signedIn(user)));
  }

  // ---- アカウント（サインイン中）

  changePassword(currentPassword: string, newPassword: string, newPasswordConfirm: string): Observable<void> {
    return this.http.put<void>(`${this.accountUrl}/password`, { currentPassword, newPassword, newPasswordConfirm });
  }

  requestEmailChange(newEmail: string, currentPassword: string): Observable<{ message: string }> {
    return this.http.put<{ message: string }>(`${this.accountUrl}/email`, { newEmail, currentPassword });
  }

  checkEmailChange(token: string): Observable<{ email: string }> {
    return this.http.get<{ email: string }>(`${this.accountUrl}/email/confirm/${encodeURIComponent(token)}`);
  }

  /** 確定後、サインイン中ならヘッダーのメールアドレスを更新する */
  confirmEmailChange(token: string): Observable<{ email: string }> {
    return this.http.post<{ email: string }>(`${this.accountUrl}/email/confirm`, { token }).pipe(
      switchMap((result) => this.loadCurrentUser(true).pipe(map(() => result))),
    );
  }

  /** 退会。サーバー側でサインアウトされるので、/me を呼び直して次の CSRF トークンを受け取る */
  withdraw(currentPassword: string): Observable<null> {
    return this.http.post<void>(`${this.accountUrl}/withdraw`, { currentPassword }).pipe(
      tap(() => this.clear()),
      switchMap(() => this.loadCurrentUser(true)),
      map(() => null),
    );
  }

  /** セッション切れなどでサインイン状態を破棄する */
  clear(): void {
    this.user.set(null);
    this.loaded = true;
  }

  private signedIn(user: User): void {
    this.user.set(user);
    this.loaded = true;
  }
}
