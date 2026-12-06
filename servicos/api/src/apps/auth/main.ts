import { startService } from '../../shared/start-service';
import { AuthModule } from './auth.module';

startService(AuthModule, 'auth');
