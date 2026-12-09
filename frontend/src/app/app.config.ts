import { ApplicationConfig, provideBrowserGlobalErrorListeners } from '@angular/core';
import { provideHttpClient, withFetch, withInterceptors } from '@angular/common/http';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { routes } from './app.routes';
import { authInterceptor } from './auth/auth.interceptor';

export const appConfig: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    provideRouter(routes, withComponentInputBinding()),
    // HttpClient は XSRF-TOKEN Cookie を読み、POST/PUT/DELETE に X-XSRF-TOKEN ヘッダーを自動で付ける
    provideHttpClient(withFetch(), withInterceptors([authInterceptor])),
  ],
};
