import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { map } from 'rxjs';
import { AuthService } from './auth.service';

/** サインインが必要な画面。未サインインならサインイン画面へ（戻り先を付ける） */
export const authGuard: CanActivateFn = (_route, state) => {
  const router = inject(Router);
  return inject(AuthService)
    .loadCurrentUser()
    .pipe(map((user) => user !== null || router.createUrlTree(['/signin'], { queryParams: { returnUrl: state.url } })));
};

/** サインイン前に使う画面（サインイン・新規登録など）。サインイン済みなら TODO 画面へ */
export const guestGuard: CanActivateFn = () => {
  const router = inject(Router);
  return inject(AuthService)
    .loadCurrentUser()
    .pipe(map((user) => user === null || router.createUrlTree(['/todos'])));
};
